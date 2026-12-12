package io.tranzfa.core.banking.provider.adapter;

import io.tranzfa.core.banking.provider.CoreBankingProvider;
import io.tranzfa.core.banking.provider.CreateAccountRequest;
import io.tranzfa.core.banking.provider.CreateAccountResponse;
import io.tranzfa.core.banking.provider.KycOnboardingSyncRequest;
import io.tranzfa.core.banking.provider.KycOnboardingSyncResponse;
import io.tranzfa.core.banking.provider.NameEnquiryRequest;
import io.tranzfa.core.banking.provider.NameEnquiryResponse;
import io.tranzfa.core.banking.provider.ProviderCardIssueRequest;
import io.tranzfa.core.banking.provider.ProviderCardIssueResponse;
import io.tranzfa.core.banking.provider.ProviderTransferRequest;
import io.tranzfa.core.banking.provider.ProviderTransferResponse;
import io.tranzfa.core.banking.provider.exception.BankingProviderException;
import io.tranzfa.core.banking.provider.exception.IdentityVerificationFailedException;
import io.tranzfa.core.common.util.CodeGenerationUtil;
import lombok.extern.slf4j.Slf4j;
import org.apache.commons.lang3.StringUtils;
import org.springframework.stereotype.Component;
import org.springframework.context.annotation.Profile;

import java.time.Instant;

@Slf4j
@Component("mockBankingProvider")
@Profile("local")
public class MockBankingProvider implements CoreBankingProvider {

    public static final String PROVIDER_NAME = "MOCK";
    public static final String DEFAULT_BANK_CODE = "090999";
    public static final String DEFAULT_BANK_NAME = "Tranzfa Digital Bank";

    @Override
    public String getProviderName() {
        return PROVIDER_NAME;
    }

    @Override
    public CreateAccountResponse createAccount(CreateAccountRequest request) {
        log.info("Local banking provider mock selected for account provisioning.");

        String identityId = null;
        int tierLevel = 1;

        if (StringUtils.isNotBlank(request.bvnOrNin())) {
            String bvnOrNin = request.bvnOrNin().trim();

            if (!bvnOrNin.matches("^\\d{11}$")) {
                log.warn("[MOCK-BANK] Identity number format validation failed.");
                throw new IdentityVerificationFailedException("Invalid BVN/NIN format: must be exactly 11 digits.");
            }

            if ("00000000000".equals(bvnOrNin) || "FailVerification".equalsIgnoreCase(request.lastName())) {
                log.warn("[MOCK-BANK] Identity verification rejected: BVN details mismatch simulated.");
                throw new IdentityVerificationFailedException(
                        "Identity verification failed: BVN details do not match provided customer name or date of birth.");
            }

            identityId = "mock_identity_" + CodeGenerationUtil.generateNumericString(12);
            tierLevel = 2;
            log.info("[MOCK-BANK] Local identity check completed.");
        }

        String allocatedNuban = "20" + CodeGenerationUtil.generateNumericString(8);
        String externalAccountId = "mock_acct_" + CodeGenerationUtil.generateNumericString(10);
        String externalCustomerId = "mock_cust_" + CodeGenerationUtil.generateNumericString(8);
        String metadataJson = String.format("{\"mode\":\"MOCK\",\"allocatedAt\":\"%s\"}", Instant.now());

        log.info("[MOCK-BANK] Local test account number allocated.");

        return CreateAccountResponse.builder()
                .accountNumber(allocatedNuban)
                .bankCode(DEFAULT_BANK_CODE)
                .bankName(DEFAULT_BANK_NAME)
                .externalAccountId(externalAccountId)
                .externalCustomerId(externalCustomerId)
                .identityId(identityId)
                .tierLevel(tierLevel)
                .metadataJson(metadataJson)
                .build();
    }

    @Override
    public NameEnquiryResponse resolveAccountName(NameEnquiryRequest request) {
        if (request == null || StringUtils.isBlank(request.accountNumber()) || !request.accountNumber().matches("^\\d{10}$")) {
            throw new BankingProviderException("Destination account number must be a valid 10-digit NUBAN.");
        }
        if ("0000000000".equals(request.accountNumber())) {
            throw new BankingProviderException("Destination account could not be verified.");
        }
        String suffix = request.accountNumber().substring(6);
        return NameEnquiryResponse.builder()
                .bankCode(request.bankCode())
                .bankName("Partner Commercial Bank")
                .accountNumber(request.accountNumber())
                .accountName("Adebayo Chidi " + suffix)
                .bvnMasked("222******" + suffix.substring(2))
                .kycLevel("2")
                .sessionId("000013" + CodeGenerationUtil.generateNumericString(24))
                .build();
    }

    @Override
    public ProviderTransferResponse executeTransfer(ProviderTransferRequest request) {
        if ("0000000000".equals(request.destinationAccountNumber())) {
            return ProviderTransferResponse.builder()
                    .status("FAILED")
                    .externalReference("mock_tx_" + CodeGenerationUtil.generateNumericString(10))
                    .sessionId("000013" + CodeGenerationUtil.generateNumericString(24))
                    .feeMinor(0L)
                    .responseCode("25")
                    .message("Destination account rejected in local test mode.")
                    .build();
        }
        return ProviderTransferResponse.builder()
                .status("COMPLETED")
                .externalReference("mock_tx_" + CodeGenerationUtil.generateNumericString(10))
                .sessionId("000013" + CodeGenerationUtil.generateNumericString(24))
                .feeMinor(1075L)
                .responseCode("00")
                .message("Transfer settled cleanly in local mock CBS mode.")
                .build();
    }

    @Override
    public ProviderTransferResponse getTransferStatus(String reference) {
        return ProviderTransferResponse.builder()
                .status("COMPLETED")
                .externalReference(reference)
                .sessionId("000013" + CodeGenerationUtil.generateNumericString(24))
                .feeMinor(1075L)
                .responseCode("00")
                .message("Transaction settled.")
                .build();
    }

    @Override
    public ProviderCardIssueResponse issueCard(ProviderCardIssueRequest request) {
        String brand = StringUtils.defaultIfBlank(request.cardBrand(), "VISA").toUpperCase();
        String prefix = switch (brand) {
            case "MASTERCARD" -> "5399";
            case "VERVE" -> "5061";
            default -> "4539";
        };
        String last4 = CodeGenerationUtil.generateNumericString(4);
        return ProviderCardIssueResponse.builder()
                .externalCardId("mock_card_" + CodeGenerationUtil.generateNumericString(10))
                .maskedPan(prefix + " **** **** " + last4)
                .expiryMonth(12)
                .expiryYear(2030)
                .status("ACTIVE")
                .build();
    }

    @Override
    public KycOnboardingSyncResponse syncCustomerKyc(KycOnboardingSyncRequest request) {
        return KycOnboardingSyncResponse.builder()
                .externalCustomerId("mock_cust_" + CodeGenerationUtil.generateNumericString(8))
                .status("PENDING_REVIEW")
                .approvedTier(request.requestedTier())
                .verificationReference("mock_kyc_" + CodeGenerationUtil.generateNumericString(8))
                .message("KYC queued for review in local mock CBS mode.")
                .build();
    }
}
