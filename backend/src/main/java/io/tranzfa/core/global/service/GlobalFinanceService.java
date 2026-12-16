package io.tranzfa.core.global.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import io.tranzfa.core.account.model.entity.Account;
import io.tranzfa.core.account.model.enums.AccountStatus;
import io.tranzfa.core.account.model.enums.AccountType;
import io.tranzfa.core.account.repository.AccountRepository;
import io.tranzfa.core.audit.service.AuditService;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.service.CustomerNotificationService;
import io.tranzfa.core.auth.service.PinService;
import io.tranzfa.core.common.constant.SecurityConstants;
import io.tranzfa.core.common.exception.InsufficientBalanceException;
import io.tranzfa.core.common.exception.InvalidPinException;
import io.tranzfa.core.common.exception.ResourceNotFoundException;
import io.tranzfa.core.common.exception.ValidationException;
import io.tranzfa.core.common.util.CodeGenerationUtil;
import io.tranzfa.core.config.GlobalProperties;
import io.tranzfa.core.global.dto.FxConvertRequest;
import io.tranzfa.core.global.dto.FxQuoteRequest;
import io.tranzfa.core.global.dto.GlobalCardSpendRequest;
import io.tranzfa.core.global.dto.GlobalOfframpRequest;
import io.tranzfa.core.global.dto.GlobalTransferRequest;
import io.tranzfa.core.global.dto.GlobalWithdrawRequest;
import io.tranzfa.core.global.model.entity.CryptoDepositAddress;
import io.tranzfa.core.global.model.entity.FxQuote;
import io.tranzfa.core.global.model.entity.FxRate;
import io.tranzfa.core.global.model.entity.FxSwap;
import io.tranzfa.core.global.model.entity.GlobalTransfer;
import io.tranzfa.core.global.repository.CryptoDepositAddressRepository;
import io.tranzfa.core.global.repository.FxQuoteRepository;
import io.tranzfa.core.global.repository.FxRateRepository;
import io.tranzfa.core.global.repository.FxSwapRepository;
import io.tranzfa.core.global.repository.GlobalTransferRepository;
import io.tranzfa.core.transaction.model.entity.BankTransaction;
import io.tranzfa.core.transaction.model.entity.LedgerEntry;
import io.tranzfa.core.transaction.repository.BankTransactionRepository;
import io.tranzfa.core.transaction.repository.LedgerEntryRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.apache.commons.lang3.StringUtils;
import org.springframework.http.MediaType;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.client.RestClient;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Duration;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

@Slf4j
@Service
@RequiredArgsConstructor
public class GlobalFinanceService {

    private static final Set<String> SUPPORTED_CURRENCIES = Set.of(
            "NGN", "USD", "EUR", "GBP", "USDC", "USDT", "USDE");

    private static final Map<String, BigDecimal> DEFAULT_USD_PER_UNIT = Map.of(
            "USD", BigDecimal.ONE,
            "USDC", BigDecimal.ONE,
            "USDT", BigDecimal.ONE,
            "USDE", BigDecimal.ONE,
            "EUR", new BigDecimal("1.08000000"),
            "GBP", new BigDecimal("1.27000000"),
            "NGN", new BigDecimal("0.00067000")
    );

    private final GlobalProperties globalProperties;
    private final ObjectMapper objectMapper;
    private final AccountRepository accountRepository;
    private final FxRateRepository fxRateRepository;
    private final FxQuoteRepository fxQuoteRepository;
    private final FxSwapRepository fxSwapRepository;
    private final CryptoDepositAddressRepository depositAddressRepository;
    private final GlobalTransferRepository globalTransferRepository;
    private final BankTransactionRepository bankTransactionRepository;
    private final LedgerEntryRepository ledgerEntryRepository;
    private final PinService pinService;
    private final CustomerNotificationService customerNotificationService;
    private final AuditService auditService;

    @Transactional(readOnly = true)
    public Map<String, Object> getDashboard(Customer customer) {
        List<Account> allAccounts = accountRepository.findAllByCustomerId(customer.getId());
        Map<String, Account> byCurrency = new LinkedHashMap<>();
        for (Account acc : allAccounts) {
            byCurrency.putIfAbsent(acc.getCurrency().toUpperCase(), acc);
        }

        double usdBal = toMajor(byCurrency.get("USD"));
        double eurBal = toMajor(byCurrency.get("EUR"));
        double gbpBal = toMajor(byCurrency.get("GBP"));
        double usdcBal = toMajor(byCurrency.get("USDC"));
        double usdtBal = toMajor(byCurrency.get("USDT"));

        BigDecimal eurUsd = resolveUsdPerUnit("EUR");
        BigDecimal gbpUsd = resolveUsdPerUnit("GBP");
        BigDecimal usdNgn = resolveRate("USD", "NGN");

        double fiatUsdEq = usdBal
                + BigDecimal.valueOf(eurBal).multiply(eurUsd).doubleValue()
                + BigDecimal.valueOf(gbpBal).multiply(gbpUsd).doubleValue();
        double stableTotal = usdcBal + usdtBal;
        double totalUsdEq = fiatUsdEq + stableTotal;
        double ngnEq = BigDecimal.valueOf(totalUsdEq).multiply(usdNgn).setScale(2, RoundingMode.HALF_UP).doubleValue();

        List<Map<String, Object>> stablecoins = List.of(
                Map.of("code", "USDC", "name", "USD Coin", "balance", usdcBal, "symbol", "$"),
                Map.of("code", "USDT", "name", "Tether USD", "balance", usdtBal, "symbol", "$")
        );

        Map<String, Object> localEq = new LinkedHashMap<>();
        localEq.put("code", "NGN");
        localEq.put("symbol", "₦");
        localEq.put("amount", ngnEq);
        localEq.put("rate", usdNgn.doubleValue());

        Map<String, Object> data = new LinkedHashMap<>();
        data.put("userId", customer.getIdentity().getPublicId());
        data.put("accountHolderName", customer.getFullName());
        data.put("status", "ACTIVE");
        data.put("totalUsdEquivalent", round2(totalUsdEq));
        data.put("availableBalanceUsd", round2(totalUsdEq));
        data.put("pendingBalanceUsd", 0.0);
        data.put("usdAccountBalance", round2(usdBal));
        data.put("eurAccountBalance", round2(eurBal));
        data.put("gbpAccountBalance", round2(gbpBal));
        data.put("stablecoinBalanceTotal", round2(stableTotal));
        data.put("stablecoins", stablecoins);
        data.put("localEquivalent", localEq);

        return Map.of("success", true, "data", data);
    }

    @Transactional
    public Map<String, Object> getUsdAccount(Customer customer) {
        Account usdAcc = getOrCreateCurrencyAccount(customer, "USD");
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("accountNumber", usdAcc.getAccountNumber());
        data.put("accountName", usdAcc.getAccountName());
        data.put("currency", "USD");
        data.put("routingNumber", "026073150");
        data.put("swiftCode", "TRZFUNY33XXX");
        data.put("bankName", "Tranzfa Global Treasury FBO Partner Bank");
        data.put("availableBalance", toMajor(usdAcc));
        data.put("status", usdAcc.getStatus().name());
        return Map.of("success", true, "data", data);
    }

    @Transactional(readOnly = true)
    public Map<String, Object> getAssetsAndNetworks() {
        List<Map<String, Object>> rates = fxRateRepository.findAllByIsActiveTrueOrderByPairAsc().stream()
                .map(r -> Map.<String, Object>of(
                        "pair", r.getPair(),
                        "rate", r.getRate(),
                        "spreadPercent", r.getSpreadPercent()))
                .toList();

        return Map.of(
                "success", true,
                "currencies", List.of("NGN", "USD", "EUR", "GBP", "USDC", "USDT", "USDE"),
                "networks", List.of("solana", "tron", "base", "polygon", "ethereum"),
                "rates", rates
        );
    }

    @Transactional
    public Map<String, Object> createQuote(Customer customer, FxQuoteRequest request) {
        String src = normalizeCurrency(request.getSourceCurrency());
        String dst = normalizeCurrency(request.getDestinationCurrency());
        if (src.equals(dst)) {
            throw new ValidationException("Source and destination currencies must differ.");
        }

        BigDecimal sourceAmount = BigDecimal.valueOf(request.getAmount()).setScale(6, RoundingMode.HALF_UP);
        BigDecimal rate = resolveRate(src, dst);
        BigDecimal spreadFraction = new BigDecimal("0.0025");
        BigDecimal netFactor = BigDecimal.ONE.subtract(spreadFraction);
        BigDecimal destAmount = sourceAmount.multiply(rate).multiply(netFactor).setScale(2, RoundingMode.HALF_UP);
        BigDecimal fee = sourceAmount.multiply(spreadFraction).setScale(4, RoundingMode.HALF_UP);

        String quoteId = "QT-" + CodeGenerationUtil.generateNumericString(10);
        Instant expiresAt = Instant.now().plusSeconds(60);

        FxQuote saved = fxQuoteRepository.save(FxQuote.builder()
                .quoteId(quoteId)
                .customer(customer)
                .sourceCurrency(src)
                .destinationCurrency(dst)
                .sourceAmount(sourceAmount)
                .destinationAmount(destAmount)
                .exchangeRate(rate)
                .fee(fee)
                .spread("0.25%")
                .status("ACTIVE")
                .expiresAt(expiresAt)
                .build());

        Map<String, Object> quoteMap = new LinkedHashMap<>();
        quoteMap.put("quoteId", saved.getQuoteId());
        quoteMap.put("sourceCurrency", saved.getSourceCurrency());
        quoteMap.put("destinationCurrency", saved.getDestinationCurrency());
        quoteMap.put("sourceAmount", saved.getSourceAmount().doubleValue());
        quoteMap.put("destinationAmount", saved.getDestinationAmount().doubleValue());
        quoteMap.put("exchangeRate", saved.getExchangeRate().doubleValue());
        quoteMap.put("fee", saved.getFee().doubleValue());
        quoteMap.put("spread", saved.getSpread());
        quoteMap.put("expiresAt", saved.getExpiresAt().toString());
        quoteMap.put("status", saved.getStatus());

        return Map.of("success", true, "quote", quoteMap);
    }

    @Transactional
    public Map<String, Object> executeConversion(Customer customer, FxConvertRequest request) {
        enforcePin(customer, request.getPin());

        FxQuote quote = fxQuoteRepository.findByQuoteIdAndCustomerId(request.getQuoteId().trim(), customer.getId())
                .orElseThrow(() -> new ResourceNotFoundException("FX quote not found."));

        if (!"ACTIVE".equalsIgnoreCase(quote.getStatus())) {
            throw new ValidationException("FX quote has already been consumed.");
        }
        if (quote.getExpiresAt().isBefore(Instant.now())) {
            quote.setStatus("EXPIRED");
            fxQuoteRepository.save(quote);
            throw new ValidationException("FX quote expired. Request a fresh quote.");
        }

        Account srcAcc = accountRepository
                .findFirstByCustomerIdAndCurrencyOrderByIdAsc(customer.getId(), quote.getSourceCurrency())
                .flatMap(a -> accountRepository.findByIdWithLock(a.getId()))
                .orElseThrow(() -> new ResourceNotFoundException(
                        "No " + quote.getSourceCurrency() + " account found for conversion."));

        long srcMinor = toMinor(quote.getSourceAmount());
        long dstMinor = toMinor(quote.getDestinationAmount());
        if (srcAcc.getAvailableBalance() < srcMinor) {
            throw new InsufficientBalanceException("Insufficient " + quote.getSourceCurrency() + " balance.");
        }

        Account dstBase = getOrCreateCurrencyAccount(customer, quote.getDestinationCurrency());
        Account dstAcc = accountRepository.findByIdWithLock(dstBase.getId()).orElse(dstBase);

        long srcBefore = srcAcc.getAvailableBalance();
        srcAcc.setAvailableBalance(srcBefore - srcMinor);
        srcAcc.setLedgerBalance(Math.max(0L, srcAcc.getLedgerBalance() - srcMinor));
        accountRepository.save(srcAcc);

        long dstBefore = dstAcc.getAvailableBalance();
        dstAcc.setAvailableBalance(dstBefore + dstMinor);
        dstAcc.setLedgerBalance(dstAcc.getLedgerBalance() + dstMinor);
        accountRepository.save(dstAcc);

        quote.setStatus("EXECUTED");
        fxQuoteRepository.save(quote);

        String reference = "FX-" + CodeGenerationUtil.generateNumericString(12);
        BankTransaction tx = bankTransactionRepository.save(BankTransaction.builder()
                .reference(reference)
                .idempotencyKey("FX-" + quote.getQuoteId())
                .customer(customer)
                .account(srcAcc)
                .amount(srcMinor)
                .fee(0L)
                .currency(quote.getSourceCurrency())
                .type("DEBIT")
                .category("FX_SWAP")
                .title("FX Convert (" + quote.getSourceCurrency() + " -> " + quote.getDestinationCurrency() + ")")
                .narration("Converted " + quote.getSourceAmount().stripTrailingZeros().toPlainString()
                        + " " + quote.getSourceCurrency() + " to "
                        + quote.getDestinationAmount().stripTrailingZeros().toPlainString()
                        + " " + quote.getDestinationCurrency())
                .status("COMPLETED")
                .recipientAccount(dstAcc.getAccountNumber())
                .recipientBankCode("FX")
                .build());

        ledgerEntryRepository.save(LedgerEntry.builder()
                .transaction(tx)
                .account(srcAcc)
                .entryType("DEBIT")
                .amount(srcMinor)
                .balanceBefore(srcBefore)
                .balanceAfter(srcAcc.getAvailableBalance())
                .build());
        ledgerEntryRepository.save(LedgerEntry.builder()
                .transaction(tx)
                .account(dstAcc)
                .entryType("CREDIT")
                .amount(dstMinor)
                .balanceBefore(dstBefore)
                .balanceAfter(dstAcc.getAvailableBalance())
                .build());

        fxSwapRepository.save(FxSwap.builder()
                .transaction(tx)
                .customer(customer)
                .reference(reference)
                .fromAsset(quote.getSourceCurrency())
                .toAsset(quote.getDestinationCurrency())
                .fromAmount(quote.getSourceAmount())
                .toAmount(quote.getDestinationAmount())
                .executionRate(quote.getExchangeRate())
                .fee(quote.getFee())
                .status("SUCCESSFUL")
                .build());

        customerNotificationService.publish(customer.getIdentity(),
                "FX Conversion Completed",
                "Converted " + quote.getSourceCurrency() + " to " + quote.getDestinationCurrency() + ".",
                "transaction");
        auditService.record(customer.getIdentity().getId(), "FX_CONVERSION_EXECUTED",
                "FX_SWAP", reference, quote.getSourceCurrency() + "->" + quote.getDestinationCurrency());

        return Map.of(
                "success", true,
                "reference", reference,
                "sourceCurrency", quote.getSourceCurrency(),
                "destinationCurrency", quote.getDestinationCurrency(),
                "destinationAmount", quote.getDestinationAmount().doubleValue(),
                "message", "FX conversion completed cleanly."
        );
    }

    @Transactional
    public Map<String, Object> executeGlobalTransfer(Customer customer, GlobalTransferRequest request) {
        String currency = normalizeCurrency(request.getCurrency());
        Account acc = accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(customer.getId(), currency)
                .flatMap(a -> accountRepository.findByIdWithLock(a.getId()))
                .orElseThrow(() -> new ResourceNotFoundException(
                        "No active " + currency + " wallet found. Convert funds first."));

        if (acc.getStatus() != AccountStatus.ACTIVE) {
            throw new ValidationException(currency + " wallet is not active.");
        }

        long amountMinor = toMinor(BigDecimal.valueOf(request.getAmount()));
        long feeMinor = "BANK_WIRE".equalsIgnoreCase(request.getRecipientType())
                ? toMinor(BigDecimal.valueOf(Math.max(0.0, globalProperties.wireFeeUsd())))
                : 0L;
        long totalDebitMinor = amountMinor + feeMinor;

        if (acc.getAvailableBalance() < totalDebitMinor) {
            throw new InsufficientBalanceException("Insufficient " + currency + " balance for wire transfer and fee.");
        }

        long before = acc.getAvailableBalance();
        long after = before - totalDebitMinor;
        acc.setAvailableBalance(after);
        acc.setLedgerBalance(Math.max(0L, acc.getLedgerBalance() - totalDebitMinor));
        accountRepository.save(acc);

        String reference = "GLB-" + CodeGenerationUtil.generateNumericString(10);
        String destAccount = extractBankAccountDetail(request.getBankDetails(), request.getRecipient());
        String cleanRecipient = request.getRecipient().trim();

        BankTransaction tx = bankTransactionRepository.save(BankTransaction.builder()
                .reference(reference)
                .idempotencyKey(reference)
                .customer(customer)
                .account(acc)
                .amount(amountMinor)
                .fee(feeMinor)
                .currency(currency)
                .type("DEBIT")
                .category("GLOBAL_TRANSFER")
                .title(cleanRecipient)
                .narration(StringUtils.defaultIfBlank(request.getMemo(), currency + " Global Wire Transfer"))
                .status("COMPLETED")
                .recipientName(cleanRecipient)
                .recipientAccount(destAccount)
                .recipientBankCode("SWIFT")
                .build());

        ledgerEntryRepository.save(LedgerEntry.builder()
                .transaction(tx)
                .account(acc)
                .entryType("DEBIT")
                .amount(totalDebitMinor)
                .balanceBefore(before)
                .balanceAfter(after)
                .build());

        globalTransferRepository.save(GlobalTransfer.builder()
                .transaction(tx)
                .customer(customer)
                .reference(reference)
                .recipientType(request.getRecipientType().trim().toUpperCase())
                .recipientName(cleanRecipient)
                .destinationAccount(destAccount)
                .currency(currency)
                .network(StringUtils.defaultIfBlank(request.getNetwork(), "SWIFT"))
                .amountMinor(amountMinor)
                .feeMinor(feeMinor)
                .memo(StringUtils.left(StringUtils.defaultString(request.getMemo()).trim(), 255))
                .status("COMPLETED")
                .build());

        customerNotificationService.publish(customer.getIdentity(),
                currency + " Wire Dispatched",
                "Global transfer " + reference + " to " + cleanRecipient + " completed.",
                "transaction");
        auditService.record(customer.getIdentity().getId(), "GLOBAL_TRANSFER_SENT",
                "GLOBAL_TRANSFER", reference, currency + " / " + cleanRecipient);

        return Map.of(
                "success", true,
                "reference", reference,
                "status", "COMPLETED",
                "currency", currency,
                "fee", BigDecimal.valueOf(feeMinor, 2).doubleValue()
        );
    }

    @Transactional
    public Map<String, Object> getOrCreateDepositAddress(Customer customer, String rawAsset, String rawNetwork) {
        String asset = normalizeCurrency(rawAsset);
        String network = StringUtils.defaultIfBlank(rawNetwork, "solana").trim().toLowerCase();

        var existing = depositAddressRepository.findByCustomerIdAndAssetAndNetwork(customer.getId(), asset, network);
        CryptoDepositAddress addr = existing.orElseGet(() -> {
            String resolvedAddress = fetchExternalCustodyAddress(customer, asset, network);
            String providerName = StringUtils.isNotBlank(globalProperties.custodyBaseUrl())
                    && StringUtils.isNotBlank(globalProperties.custodyApiKey())
                    ? "CUSTODY_API"
                    : "CUSTODY_SANDBOX";
            if (resolvedAddress == null) {
                resolvedAddress = deriveDeterministicDepositAddress(customer.getId(), asset, network);
            }
            return depositAddressRepository.save(CryptoDepositAddress.builder()
                    .customer(customer)
                    .asset(asset)
                    .network(network)
                    .address(resolvedAddress)
                    .providerName(providerName)
                    .build());
        });

        getOrCreateCurrencyAccount(customer, asset);

        return Map.of(
                "success", true,
                "asset", addr.getAsset(),
                "network", addr.getNetwork(),
                "address", addr.getAddress(),
                "provider", addr.getProviderName()
        );
    }

    @Transactional
    public Map<String, Object> executeWithdrawal(Customer customer, GlobalWithdrawRequest request) {
        String asset = normalizeCurrency(request.getAsset());
        String network = request.getNetwork().trim().toLowerCase();
        String walletAddr = request.getWalletAddress().trim();
        if (walletAddr.length() < 10) {
            throw new ValidationException("Destination wallet address is invalid.");
        }

        Account acc = accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(customer.getId(), asset)
                .flatMap(a -> accountRepository.findByIdWithLock(a.getId()))
                .orElseThrow(() -> new ResourceNotFoundException("No " + asset + " wallet balance found."));

        long amountMinor = toMinor(BigDecimal.valueOf(request.getAmount()));
        long feeMinor = toMinor(BigDecimal.valueOf(Math.max(0.0, globalProperties.onchainFeeUsd())));
        long totalDebit = amountMinor + feeMinor;

        if (acc.getAvailableBalance() < totalDebit) {
            throw new InsufficientBalanceException("Insufficient " + asset + " balance for withdrawal and network fee.");
        }

        long before = acc.getAvailableBalance();
        long after = before - totalDebit;
        acc.setAvailableBalance(after);
        acc.setLedgerBalance(Math.max(0L, acc.getLedgerBalance() - totalDebit));
        accountRepository.save(acc);

        String reference = "DIG-" + CodeGenerationUtil.generateNumericString(10);
        BankTransaction tx = bankTransactionRepository.save(BankTransaction.builder()
                .reference(reference)
                .idempotencyKey(reference)
                .customer(customer)
                .account(acc)
                .amount(amountMinor)
                .fee(feeMinor)
                .currency(asset)
                .type("DEBIT")
                .category("STABLECOIN_SEND")
                .title("On-Chain Send (" + asset + ")")
                .narration(network + " withdrawal to " + StringUtils.abbreviate(walletAddr, 20))
                .status("COMPLETED")
                .recipientAccount(walletAddr)
                .recipientBankCode(network.toUpperCase())
                .build());

        ledgerEntryRepository.save(LedgerEntry.builder()
                .transaction(tx)
                .account(acc)
                .entryType("DEBIT")
                .amount(totalDebit)
                .balanceBefore(before)
                .balanceAfter(after)
                .build());

        globalTransferRepository.save(GlobalTransfer.builder()
                .transaction(tx)
                .customer(customer)
                .reference(reference)
                .recipientType("ON_CHAIN")
                .recipientName(StringUtils.abbreviate(walletAddr, 64))
                .destinationAccount(walletAddr)
                .currency(asset)
                .network(network)
                .amountMinor(amountMinor)
                .feeMinor(feeMinor)
                .memo(network + " payout")
                .status("COMPLETED")
                .build());

        customerNotificationService.publish(customer.getIdentity(),
                asset + " Transfer Submitted",
                "On-chain withdrawal " + reference + " on " + network + " completed.",
                "transaction");
        auditService.record(customer.getIdentity().getId(), "STABLECOIN_WITHDRAWN",
                "GLOBAL_TRANSFER", reference, asset + "/" + network);

        return Map.of(
                "success", true,
                "reference", reference,
                "asset", asset,
                "network", network,
                "status", "COMPLETED"
        );
    }

    @Transactional
    public Map<String, Object> executeNairaOfframp(Customer customer, GlobalOfframpRequest request) {
        enforcePin(customer, request.getPin());

        String sourceAsset = normalizeCurrency(request.getSourceAsset());
        if ("NGN".equals(sourceAsset)) {
            throw new ValidationException("Select a USD, EUR, GBP, or stablecoin wallet to cash out to Naira.");
        }

        String settlementTarget = StringUtils.defaultIfBlank(request.getSettlementTarget(), "WALLET")
                .trim()
                .toUpperCase();
        if (!"WALLET".equals(settlementTarget) && !"BANK".equals(settlementTarget)) {
            throw new ValidationException("Unsupported cash-out settlement target: " + settlementTarget);
        }

        String destBankName = StringUtils.defaultIfBlank(request.getDestinationBankName(), "Tranzfa Naira Wallet").trim();
        String destBankCode = StringUtils.defaultIfBlank(request.getDestinationBankCode(), "090286").trim();
        String destAccount = StringUtils.defaultString(request.getDestinationAccountNumber()).trim();
        String destAccountName = StringUtils.defaultIfBlank(request.getDestinationAccountName(), customer.getFullName()).trim();

        if ("BANK".equals(settlementTarget)) {
            if (!destAccount.matches("\\d{10}")) {
                throw new ValidationException("Enter a valid 10-digit Nigerian destination account number.");
            }
            if (StringUtils.isBlank(request.getDestinationBankName())) {
                throw new ValidationException("Select a destination Nigerian bank.");
            }
        }

        Account srcAcc = accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(customer.getId(), sourceAsset)
                .flatMap(a -> accountRepository.findByIdWithLock(a.getId()))
                .orElseThrow(() -> new ResourceNotFoundException("No active " + sourceAsset + " wallet found."));

        if (srcAcc.getStatus() != AccountStatus.ACTIVE) {
            throw new ValidationException(sourceAsset + " wallet is not active.");
        }

        BigDecimal sourceAmount = BigDecimal.valueOf(request.getAmount()).setScale(2, RoundingMode.HALF_UP);
        long srcMinor = toMinor(sourceAmount);
        if (srcAcc.getAvailableBalance() < srcMinor) {
            throw new InsufficientBalanceException("Insufficient " + sourceAsset + " balance for cash-out.");
        }

        BigDecimal rate = resolveRate(sourceAsset, "NGN");
        BigDecimal spreadFraction = new BigDecimal("0.0025");
        BigDecimal netFactor = BigDecimal.ONE.subtract(spreadFraction);
        BigDecimal ngnAmount = sourceAmount.multiply(rate).multiply(netFactor).setScale(2, RoundingMode.HALF_UP);
        BigDecimal feeUsdEq = sourceAmount.multiply(spreadFraction).setScale(2, RoundingMode.HALF_UP);
        long ngnMinor = toMinor(ngnAmount);

        long srcBefore = srcAcc.getAvailableBalance();
        srcAcc.setAvailableBalance(srcBefore - srcMinor);
        srcAcc.setLedgerBalance(Math.max(0L, srcAcc.getLedgerBalance() - srcMinor));
        accountRepository.save(srcAcc);

        Account ngnTargetAcc = accountRepository
                .findFirstByCustomerIdAndCurrencyOrderByIdAsc(customer.getId(), "NGN")
                .orElseGet(() -> getOrCreateCurrencyAccount(customer, "NGN"));

        String recipientDisplayAccount = "WALLET".equals(settlementTarget)
                ? ngnTargetAcc.getAccountNumber()
                : destAccount;

        String reference = "OFR-" + CodeGenerationUtil.generateNumericString(10);
        BankTransaction tx = bankTransactionRepository.save(BankTransaction.builder()
                .reference(reference)
                .idempotencyKey(reference)
                .customer(customer)
                .account(srcAcc)
                .amount(srcMinor)
                .fee(toMinor(feeUsdEq))
                .currency(sourceAsset)
                .type("DEBIT")
                .category("GLOBAL_OFFRAMP")
                .title("WALLET".equals(settlementTarget)
                        ? sourceAsset + " Cash Out to Naira Wallet"
                        : sourceAsset + " Cash Out to " + destBankName)
                .narration("Converted " + sourceAmount.toPlainString() + " " + sourceAsset
                        + " to ₦" + ngnAmount.toPlainString() + " (" + settlementTarget + ")")
                .status("COMPLETED")
                .recipientName(destAccountName)
                .recipientAccount(recipientDisplayAccount)
                .recipientBankCode("WALLET".equals(settlementTarget) ? "NGN_WALLET" : destBankCode)
                .recipientBankName(destBankName)
                .build());

        ledgerEntryRepository.save(LedgerEntry.builder()
                .transaction(tx)
                .account(srcAcc)
                .entryType("DEBIT")
                .amount(srcMinor)
                .balanceBefore(srcBefore)
                .balanceAfter(srcAcc.getAvailableBalance())
                .build());

        if ("WALLET".equals(settlementTarget)) {
            Account lockedNgn = accountRepository.findByIdWithLock(ngnTargetAcc.getId()).orElse(ngnTargetAcc);
            long ngnBefore = lockedNgn.getAvailableBalance();
            lockedNgn.setAvailableBalance(ngnBefore + ngnMinor);
            lockedNgn.setLedgerBalance(lockedNgn.getLedgerBalance() + ngnMinor);
            accountRepository.save(lockedNgn);

            ledgerEntryRepository.save(LedgerEntry.builder()
                    .transaction(tx)
                    .account(lockedNgn)
                    .entryType("CREDIT")
                    .amount(ngnMinor)
                    .balanceBefore(ngnBefore)
                    .balanceAfter(lockedNgn.getAvailableBalance())
                    .build());
        }

        fxSwapRepository.save(FxSwap.builder()
                .transaction(tx)
                .customer(customer)
                .reference(reference)
                .fromAsset(sourceAsset)
                .toAsset("NGN")
                .fromAmount(sourceAmount)
                .toAmount(ngnAmount)
                .executionRate(rate)
                .fee(feeUsdEq)
                .status("SUCCESSFUL")
                .build());

        String summaryMsg = "WALLET".equals(settlementTarget)
                ? "Credited ₦" + ngnAmount.toPlainString() + " to your Tranzfa Naira wallet."
                : "Dispatched ₦" + ngnAmount.toPlainString() + " to " + destBankName + " (" + destAccount + ").";

        customerNotificationService.publish(customer.getIdentity(),
                sourceAsset + " Cash-Out Completed",
                summaryMsg,
                "transaction");
        auditService.record(customer.getIdentity().getId(), "GLOBAL_NAIRA_OFFRAMP",
                "GLOBAL_OFFRAMP", reference, sourceAsset + "->NGN/" + settlementTarget);

        Map<String, Object> result = new LinkedHashMap<>();
        result.put("success", true);
        result.put("reference", reference);
        result.put("sourceAsset", sourceAsset);
        result.put("sourceAmount", sourceAmount.doubleValue());
        result.put("destinationCurrency", "NGN");
        result.put("destinationAmount", ngnAmount.doubleValue());
        result.put("exchangeRate", rate.doubleValue());
        result.put("fee", feeUsdEq.doubleValue());
        result.put("settlementTarget", settlementTarget);
        result.put("recipientBank", destBankName);
        result.put("recipientAccount", recipientDisplayAccount);
        result.put("status", "COMPLETED");
        result.put("message", summaryMsg);
        return result;
    }

    @Transactional
    public Map<String, Object> authorizeCardSpend(Customer customer, GlobalCardSpendRequest request) {
        if (StringUtils.isNotBlank(request.getPin())) {
            enforcePin(customer, request.getPin());
        }
        String asset = normalizeCurrency(StringUtils.defaultIfBlank(request.getFundingAsset(), "USDC"));
        Account acc = accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(customer.getId(), asset)
                .flatMap(a -> accountRepository.findByIdWithLock(a.getId()))
                .orElseThrow(() -> new ResourceNotFoundException("No " + asset + " funding wallet found."));

        long amountMinor = toMinor(BigDecimal.valueOf(request.getAmount()));
        if (acc.getAvailableBalance() < amountMinor) {
            throw new InsufficientBalanceException("Insufficient " + asset + " balance for card spend.");
        }

        long before = acc.getAvailableBalance();
        long after = before - amountMinor;
        acc.setAvailableBalance(after);
        acc.setLedgerBalance(Math.max(0L, acc.getLedgerBalance() - amountMinor));
        accountRepository.save(acc);

        double cashbackUsd = round2(request.getAmount() * 0.02);
        long rewardPoints = Math.max(1L, Math.round(request.getAmount() * 10.0));

        String reference = "CRD-" + CodeGenerationUtil.generateNumericString(10);
        BankTransaction tx = bankTransactionRepository.save(BankTransaction.builder()
                .reference(reference)
                .idempotencyKey(reference)
                .customer(customer)
                .account(acc)
                .amount(amountMinor)
                .fee(0L)
                .currency(asset)
                .type("DEBIT")
                .category("GLOBAL_CARD_SPEND")
                .title(request.getMerchantName().trim())
                .narration("Global Visa spend funded by " + asset + " (2% cashback earned)")
                .status("COMPLETED")
                .recipientName(request.getMerchantName().trim())
                .build());

        ledgerEntryRepository.save(LedgerEntry.builder()
                .transaction(tx)
                .account(acc)
                .entryType("DEBIT")
                .amount(amountMinor)
                .balanceBefore(before)
                .balanceAfter(after)
                .build());

        auditService.record(customer.getIdentity().getId(), "GLOBAL_CARD_SPEND",
                "TRANSACTION", reference, asset + " " + request.getAmount());

        Map<String, Object> result = new LinkedHashMap<>();
        result.put("success", true);
        result.put("reference", reference);
        result.put("merchantName", request.getMerchantName().trim());
        result.put("fundingAsset", asset);
        result.put("amount", round2(request.getAmount()));
        result.put("cashbackEarned", cashbackUsd);
        result.put("cashbackAsset", "USD");
        result.put("rewardPoints", rewardPoints);
        result.put("remainingBalance", toMajor(acc));
        result.put("status", "AUTHORIZED");
        return result;
    }

    private void enforcePin(Customer customer, String rawPin) {
        if (!pinService.isPinSet(customer.getIdentity())) {
            throw new InvalidPinException(SecurityConstants.FACTOR_3_REQUIRED_MSG);
        }
        if (StringUtils.isBlank(rawPin) || !pinService.verifyPin(customer.getIdentity(), rawPin.trim())) {
            throw new InvalidPinException("Incorrect 4-digit transaction PIN.");
        }
    }

    private Account getOrCreateCurrencyAccount(Customer customer, String currency) {
        return accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(customer.getId(), currency)
                .orElseGet(() -> accountRepository.save(Account.builder()
                        .customer(customer)
                        .accountNumber(currency + "-" + CodeGenerationUtil.generateNumericString(10))
                        .accountName(customer.getFullName() + " / " + currency)
                        .currency(currency)
                        .accountType(AccountType.WALLET)
                        .status(AccountStatus.ACTIVE)
                        .availableBalance(0L)
                        .ledgerBalance(0L)
                        .dailyLimit(10_000_000L)
                        .build()));
    }

    private BigDecimal resolveRate(String from, String to) {
        if (from.equals(to)) {
            return BigDecimal.ONE;
        }
        var direct = fxRateRepository.findByPairIgnoreCaseAndIsActiveTrue(from + "_" + to);
        if (direct.isPresent()) {
            return direct.get().getRate();
        }
        var inverse = fxRateRepository.findByPairIgnoreCaseAndIsActiveTrue(to + "_" + from);
        if (inverse.isPresent() && inverse.get().getRate().signum() > 0) {
            return BigDecimal.ONE.divide(inverse.get().getRate(), 8, RoundingMode.HALF_UP);
        }
        BigDecimal fromUsd = resolveUsdPerUnit(from);
        BigDecimal toUsd = resolveUsdPerUnit(to);
        return fromUsd.divide(toUsd, 8, RoundingMode.HALF_UP);
    }

    private BigDecimal resolveUsdPerUnit(String currency) {
        if ("USD".equals(currency)) {
            return BigDecimal.ONE;
        }
        var direct = fxRateRepository.findByPairIgnoreCaseAndIsActiveTrue(currency + "_USD");
        if (direct.isPresent()) {
            return direct.get().getRate();
        }
        var inv = fxRateRepository.findByPairIgnoreCaseAndIsActiveTrue("USD_" + currency);
        if (inv.isPresent() && inv.get().getRate().signum() > 0) {
            return BigDecimal.ONE.divide(inv.get().getRate(), 8, RoundingMode.HALF_UP);
        }
        return DEFAULT_USD_PER_UNIT.getOrDefault(currency, BigDecimal.ONE);
    }

    private String normalizeCurrency(String raw) {
        String normalized = StringUtils.defaultString(raw).trim().toUpperCase();
        if (!SUPPORTED_CURRENCIES.contains(normalized)) {
            throw new ValidationException("Unsupported currency/asset: " + raw);
        }
        return normalized;
    }

    private String extractBankAccountDetail(Map<String, Object> details, String fallback) {
        if (details != null && details.get("account") != null) {
            String acc = details.get("account").toString().trim();
            if (!acc.isEmpty()) return acc;
        }
        return fallback;
    }

    private String fetchExternalCustodyAddress(Customer customer, String asset, String network) {
        if (StringUtils.isBlank(globalProperties.custodyBaseUrl())
                || StringUtils.isBlank(globalProperties.custodyApiKey())) {
            return null;
        }
        try {
            SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
            factory.setConnectTimeout(Duration.ofSeconds(6));
            factory.setReadTimeout(Duration.ofSeconds(12));
            String raw = RestClient.builder()
                    .baseUrl(globalProperties.custodyBaseUrl().trim().replaceAll("/+$", ""))
                    .requestFactory(factory)
                    .build()
                    .post()
                    .uri("/v1/deposit-addresses")
                    .contentType(MediaType.APPLICATION_JSON)
                    .header("Authorization", "Bearer " + globalProperties.custodyApiKey().trim())
                    .body(Map.of(
                            "customerId", customer.getIdentity().getPublicId(),
                            "asset", asset,
                            "network", network))
                    .retrieve()
                    .body(String.class);
            JsonNode node = objectMapper.readTree(raw);
            String addr = node.path("address").asText(node.path("data").path("address").asText(""));
            return StringUtils.isNotBlank(addr) ? addr.trim() : null;
        } catch (Exception ex) {
            log.warn("Custody provider address generation failed; using deterministic sandbox address: {}", ex.getMessage());
            return null;
        }
    }

    private String deriveDeterministicDepositAddress(Long customerId, String asset, String network) {
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            byte[] hash = md.digest(("tranzfa-custody:" + customerId + ":" + asset + ":" + network)
                    .getBytes(StandardCharsets.UTF_8));
            StringBuilder hex = new StringBuilder();
            for (byte b : hash) {
                hex.append(String.format("%02x", b));
            }
            if ("solana".equals(network)) {
                return encodeBase58(hash).substring(0, Math.min(44, encodeBase58(hash).length()));
            }
            if ("tron".equals(network)) {
                return "T" + encodeBase58(hash).substring(0, 33);
            }
            return "0x" + hex.substring(0, 40);
        } catch (Exception ex) {
            return "0x" + CodeGenerationUtil.generateNumericString(40);
        }
    }

    private String encodeBase58(byte[] input) {
        final String alphabet = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz";
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < 44; i++) {
            int idx = Byte.toUnsignedInt(input[i % input.length]) % alphabet.length();
            sb.append(alphabet.charAt(idx));
        }
        return sb.toString();
    }

    private long toMinor(BigDecimal major) {
        return major.setScale(2, RoundingMode.HALF_UP).movePointRight(2).longValueExact();
    }

    private double toMajor(Account acc) {
        return acc == null ? 0.0 : BigDecimal.valueOf(acc.getAvailableBalance(), 2).doubleValue();
    }

    private double round2(double value) {
        return BigDecimal.valueOf(value).setScale(2, RoundingMode.HALF_UP).doubleValue();
    }
}
