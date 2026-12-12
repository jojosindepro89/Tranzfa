package io.tranzfa.core.banking.provider;

import io.tranzfa.core.banking.provider.exception.BankingProviderException;

public interface CoreBankingProvider {

    String getProviderName();

    CreateAccountResponse createAccount(CreateAccountRequest request);

    default NameEnquiryResponse resolveAccountName(NameEnquiryRequest request) {
        throw new BankingProviderException("Name enquiry is not implemented by provider " + getProviderName());
    }

    default ProviderTransferResponse executeTransfer(ProviderTransferRequest request) {
        throw new BankingProviderException("Interbank transfer execution is not implemented by provider " + getProviderName());
    }

    default ProviderTransferResponse getTransferStatus(String reference) {
        throw new BankingProviderException("Transfer status lookup is not implemented by provider " + getProviderName());
    }

    default ProviderCardIssueResponse issueCard(ProviderCardIssueRequest request) {
        throw new BankingProviderException("Card issuance is not implemented by provider " + getProviderName());
    }

    default KycOnboardingSyncResponse syncCustomerKyc(KycOnboardingSyncRequest request) {
        throw new BankingProviderException("KYC sync is not implemented by provider " + getProviderName());
    }
}
