package io.tranzfa.core.transfer.service;

import io.tranzfa.core.account.model.entity.Account;
import io.tranzfa.core.account.model.entity.ExternalAccountMapping;
import io.tranzfa.core.account.model.enums.AccountStatus;
import io.tranzfa.core.account.repository.AccountRepository;
import io.tranzfa.core.account.repository.ExternalAccountMappingRepository;
import io.tranzfa.core.audit.service.AuditService;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.model.entity.Identity;
import io.tranzfa.core.auth.model.entity.PinCredential;
import io.tranzfa.core.auth.repository.PinCredentialRepository;
import io.tranzfa.core.auth.service.CustomerNotificationService;
import io.tranzfa.core.auth.service.PinService;
import io.tranzfa.core.banking.provider.CoreBankingProvider;
import io.tranzfa.core.banking.provider.NameEnquiryRequest;
import io.tranzfa.core.banking.provider.NameEnquiryResponse;
import io.tranzfa.core.banking.provider.ProviderTransferRequest;
import io.tranzfa.core.banking.provider.ProviderTransferResponse;
import io.tranzfa.core.banking.provider.exception.BankingProviderException;
import io.tranzfa.core.common.constant.SecurityConstants;
import io.tranzfa.core.common.exception.InsufficientBalanceException;
import io.tranzfa.core.common.exception.InvalidPinException;
import io.tranzfa.core.common.exception.ResourceNotFoundException;
import io.tranzfa.core.common.exception.UnauthorizedException;
import io.tranzfa.core.common.exception.ValidationException;
import io.tranzfa.core.common.util.CodeGenerationUtil;
import io.tranzfa.core.config.AppProperties;
import io.tranzfa.core.transaction.model.entity.BankTransaction;
import io.tranzfa.core.transaction.model.entity.ExternalTransactionMapping;
import io.tranzfa.core.transaction.model.entity.LedgerEntry;
import io.tranzfa.core.transaction.repository.BankTransactionRepository;
import io.tranzfa.core.transaction.repository.ExternalTransactionMappingRepository;
import io.tranzfa.core.transaction.repository.LedgerEntryRepository;
import io.tranzfa.core.transaction.service.CbnLimitPolicyService;
import io.tranzfa.core.transfer.dto.NameEnquiryApiRequest;
import io.tranzfa.core.transfer.dto.TransferRequest;
import io.tranzfa.core.transfer.dto.TransferResponse;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.apache.commons.lang3.StringUtils;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Slf4j
@Service
@RequiredArgsConstructor
public class TransferService {

    private final CoreBankingProvider coreBankingProvider;
    private final AccountRepository accountRepository;
    private final ExternalAccountMappingRepository externalAccountMappingRepository;
    private final BankTransactionRepository bankTransactionRepository;
    private final LedgerEntryRepository ledgerEntryRepository;
    private final ExternalTransactionMappingRepository externalTransactionMappingRepository;
    private final PinService pinService;
    private final PinCredentialRepository pinCredentialRepository;
    private final CbnLimitPolicyService cbnLimitPolicyService;
    private final CustomerNotificationService customerNotificationService;
    private final AuditService auditService;
    private final AppProperties appProperties;

    public Map<String, Object> resolveAccountName(NameEnquiryApiRequest request) {
        NameEnquiryResponse res = coreBankingProvider.resolveAccountName(
                NameEnquiryRequest.builder()
                        .bankCode(request.getBankCode().trim())
                        .accountNumber(request.getAccountNumber().trim())
                        .build());

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("status", "success");
        body.put("bank_code", res.bankCode());
        body.put("bank_name", res.bankName());
        body.put("account_number", res.accountNumber());
        body.put("account_name", res.accountName());
        body.put("bvn_masked", res.bvnMasked());
        body.put("kyc_level", res.kycLevel());
        body.put("session_id", res.sessionId());
        return body;
    }

    @Transactional
    public TransferResponse executeTransfer(Customer customer, TransferRequest request, String pinHeader) {
        String idempotencyKey = request.getIdempotencyKey().trim();
        var existingOpt = bankTransactionRepository.findByIdempotencyKey(idempotencyKey);
        if (existingOpt.isPresent()) {
            BankTransaction existing = existingOpt.get();
            if (!existing.getCustomer().getId().equals(customer.getId())) {
                throw new UnauthorizedException("Idempotency key belongs to a different account.");
            }
            String existingSession = externalTransactionMappingRepository.findByTransactionId(existing.getId())
                    .map(ExternalTransactionMapping::getSessionId)
                    .orElse(null);
            return TransferResponse.from(existing, existingSession, "Idempotent transfer status returned.");
        }

        enforcePinFactor(customer.getIdentity(), firstNonBlank(request.getPin(), pinHeader));

        Account sourceAccount = accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(customer.getId(), "NGN")
                .flatMap(a -> accountRepository.findByIdWithLock(a.getId()))
                .orElseThrow(() -> new ResourceNotFoundException("Primary NGN account not found."));

        if (sourceAccount.getStatus() != AccountStatus.ACTIVE) {
            throw new ValidationException("Account is not active for outbound transfers (" + sourceAccount.getStatus() + ").");
        }

        long amountMinor = request.getAmountMinor();
        cbnLimitPolicyService.validateOutflowAllowed(customer, sourceAccount, amountMinor);

        long feeMinor = computeTransferFeeMinor(sourceAccount, request.getDestinationBankCode(), request.getDestinationAccountNumber());
        long totalDebitMinor = amountMinor + feeMinor;

        if (sourceAccount.getAvailableBalance() < totalDebitMinor) {
            throw new InsufficientBalanceException("Insufficient available balance for transfer and applicable NIP fee.");
        }

        long balanceBefore = sourceAccount.getAvailableBalance();
        long balanceAfter = balanceBefore - totalDebitMinor;
        sourceAccount.setAvailableBalance(balanceAfter);
        accountRepository.save(sourceAccount);

        String reference = "TZF-" + CodeGenerationUtil.generateNumericString(12);
        String recipientName = StringUtils.defaultIfBlank(request.getDestinationAccountName(), "Beneficiary Account");

        BankTransaction tx = bankTransactionRepository.save(BankTransaction.builder()
                .reference(reference)
                .idempotencyKey(idempotencyKey)
                .customer(customer)
                .account(sourceAccount)
                .amount(amountMinor)
                .fee(feeMinor)
                .currency(sourceAccount.getCurrency())
                .type("DEBIT")
                .category("TRANSFER")
                .title("Transfer to " + recipientName)
                .narration(StringUtils.defaultIfBlank(request.getNarration(), "Transfer from Tranzfa"))
                .status("PROCESSING")
                .recipientName(recipientName)
                .recipientAccount(request.getDestinationAccountNumber().trim())
                .recipientBankCode(request.getDestinationBankCode().trim())
                .recipientBankName(request.getDestinationBankName())
                .build());

        ledgerEntryRepository.save(LedgerEntry.builder()
                .transaction(tx)
                .account(sourceAccount)
                .entryType("DEBIT")
                .amount(totalDebitMinor)
                .balanceBefore(balanceBefore)
                .balanceAfter(balanceAfter)
                .build());

        String externalAccountId = externalAccountMappingRepository.findByAccountIdAndIsPrimaryTrue(sourceAccount.getId())
                .map(ExternalAccountMapping::getExternalAccountId)
                .orElse(null);

        ProviderTransferResponse cbsResponse;
        try {
            cbsResponse = coreBankingProvider.executeTransfer(ProviderTransferRequest.builder()
                    .idempotencyKey(idempotencyKey)
                    .reference(reference)
                    .sourceAccountNumber(sourceAccount.getAccountNumber())
                    .sourceExternalAccountId(externalAccountId)
                    .destinationBankCode(request.getDestinationBankCode().trim())
                    .destinationAccountNumber(request.getDestinationAccountNumber().trim())
                    .destinationAccountName(recipientName)
                    .amountMinor(amountMinor)
                    .currency(sourceAccount.getCurrency())
                    .narration(tx.getNarration())
                    .build());
        } catch (RuntimeException ex) {
            reverseFailedDebit(sourceAccount, tx, totalDebitMinor, "CBS transfer dispatch failed");
            auditService.record(customer.getIdentity().getId(), "TRANSFER_FAILED", "TRANSACTION", reference,
                    "Transfer failed during CBS dispatch.");
            throw ex;
        }

        String cbsStatus = StringUtils.defaultIfBlank(cbsResponse.status(), "PROCESSING").toUpperCase();
        if ("FAILED".equals(cbsStatus) || "REVERSED".equals(cbsStatus) || "DECLINED".equals(cbsStatus)) {
            reverseFailedDebit(sourceAccount, tx, totalDebitMinor, cbsResponse.message());
            auditService.record(customer.getIdentity().getId(), "TRANSFER_DECLINED", "TRANSACTION", reference,
                    cbsResponse.message());
            return TransferResponse.from(tx, cbsResponse.sessionId(),
                    StringUtils.defaultIfBlank(cbsResponse.message(), "Transfer was declined by the banking rail."));
        }

        if ("COMPLETED".equals(cbsStatus) || "SUCCESS".equals(cbsStatus) || "SUCCESSFUL".equals(cbsStatus)) {
            tx.setStatus("COMPLETED");
            sourceAccount.setLedgerBalance(Math.max(0L, sourceAccount.getLedgerBalance() - totalDebitMinor));
            accountRepository.save(sourceAccount);
        } else {
            tx.setStatus("PROCESSING");
        }
        bankTransactionRepository.save(tx);

        externalTransactionMappingRepository.save(ExternalTransactionMapping.builder()
                .transaction(tx)
                .provider(coreBankingProvider.getProviderName())
                .externalReference(cbsResponse.externalReference())
                .sessionId(cbsResponse.sessionId())
                .responseCode(cbsResponse.responseCode())
                .responseMessage(cbsResponse.message())
                .rawPayload(cbsResponse.rawPayload())
                .build());

        customerNotificationService.publish(
                customer.getIdentity(),
                "Transfer " + ("COMPLETED".equals(tx.getStatus()) ? "Successful" : "Processing"),
                "Your transfer request (" + reference + ") has been submitted.",
                "transaction");
        auditService.record(customer.getIdentity().getId(), "TRANSFER_" + tx.getStatus(), "TRANSACTION", reference,
                "Destination bank " + request.getDestinationBankCode() + ", amountMinor=" + amountMinor);

        return TransferResponse.from(tx, cbsResponse.sessionId(),
                StringUtils.defaultIfBlank(cbsResponse.message(), "Transfer accepted."));
    }

    @Transactional(readOnly = true)
    public List<TransferResponse> listCustomerTransactions(Long customerId) {
        return bankTransactionRepository.findTop50ByCustomerIdOrderByCreatedOnDesc(customerId).stream()
                .map(tx -> TransferResponse.from(tx, null, tx.getNarration()))
                .toList();
    }

    private void reverseFailedDebit(Account account, BankTransaction tx, long totalDebitMinor, String reason) {
        long before = account.getAvailableBalance();
        long restored = before + totalDebitMinor;
        account.setAvailableBalance(restored);
        accountRepository.save(account);

        tx.setStatus("FAILED");
        tx.setFailureReason(StringUtils.left(StringUtils.defaultIfBlank(reason, "Transfer failed"), 500));
        bankTransactionRepository.save(tx);

        ledgerEntryRepository.save(LedgerEntry.builder()
                .transaction(tx)
                .account(account)
                .entryType("CREDIT")
                .amount(totalDebitMinor)
                .balanceBefore(before)
                .balanceAfter(restored)
                .build());
    }

    private void enforcePinFactor(Identity identity, String rawPin) {
        if (!pinService.isPinSet(identity)) {
            throw new InvalidPinException(SecurityConstants.FACTOR_3_REQUIRED_MSG);
        }
        if (StringUtils.isNotBlank(rawPin)) {
            pinService.verifyPin(identity, rawPin.trim());
            return;
        }
        PinCredential cred = pinCredentialRepository.findByIdentityId(identity.getId())
                .orElseThrow(() -> new InvalidPinException(SecurityConstants.FACTOR_3_REQUIRED_MSG));
        if (cred.isLocked()) {
            throw new InvalidPinException("Transaction PIN is temporarily locked due to failed verification attempts.");
        }
    }

    private long computeTransferFeeMinor(Account sourceAccount, String destinationBankCode, String destinationAccountNumber) {
        if (sourceAccount.getAccountNumber().equals(destinationAccountNumber)) {
            return 0L;
        }
        double feeNgn = appProperties.banking() != null ? appProperties.banking().interbankTransferFeeNgn() : 10.75;
        return feeNgn > 0 ? BigDecimal.valueOf(feeNgn).movePointRight(2).longValue() : 0L;
    }

    private String firstNonBlank(String a, String b) {
        return StringUtils.isNotBlank(a) ? a : b;
    }
}
