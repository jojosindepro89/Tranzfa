package io.tranzfa.core.banking.provider.adapter;

import com.fasterxml.jackson.databind.ObjectMapper;
import io.tranzfa.core.banking.provider.CreateAccountRequest;
import io.tranzfa.core.banking.provider.CreateAccountResponse;
import io.tranzfa.core.banking.provider.NameEnquiryRequest;
import io.tranzfa.core.banking.provider.NameEnquiryResponse;
import io.tranzfa.core.banking.provider.ProviderTransferRequest;
import io.tranzfa.core.banking.provider.ProviderTransferResponse;
import io.tranzfa.core.banking.provider.exception.BankingProviderException;
import io.tranzfa.core.config.OrebanProperties;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.header;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.method;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;

class OrebanBankingProviderTest {

    private MockRestServiceServer mockServer;
    private OrebanBankingProvider provider;

    @BeforeEach
    void setUp() {
        RestClient.Builder builder = RestClient.builder().baseUrl("https://sandbox.oreban.ng");
        mockServer = MockRestServiceServer.bindTo(builder).build();
        OrebanProperties props = new OrebanProperties(
                "https://sandbox.oreban.ng",
                "ob_live_key",
                "tranzfa_client",
                "",
                "whsec_ob",
                "090999",
                "Tranzfa Digital Bank",
                "/api/v1/customers/accounts",
                "/api/v1/transfers/name-enquiry",
                "/api/v1/transfers",
                "/api/v1/transfers/{reference}",
                "/api/v1/kyc/verify",
                "/api/v1/cards",
                10,
                25
        );
        provider = new OrebanBankingProvider(props, builder.build(), new ObjectMapper());
    }

    @Test
    @DisplayName("Should onboard customer and extract NUBAN and CIF from Oreban CBS response")
    void shouldCreateAccountViaOreban() {
        mockServer.expect(requestTo("https://sandbox.oreban.ng/api/v1/customers/accounts"))
                .andExpect(method(HttpMethod.POST))
                .andExpect(header("X-Api-Key", "ob_live_key"))
                .andExpect(header("X-Client-Id", "tranzfa_client"))
                .andRespond(withSuccess("""
                        {
                          "status": "success",
                          "data": {
                            "accountNumber": "3019283746",
                            "bankCode": "090999",
                            "bankName": "Tranzfa Digital Bank",
                            "accountId": "ob_acct_101",
                            "customerId": "ob_cif_889",
                            "kycVerificationId": "ob_kyc_77",
                            "tierLevel": 2
                          }
                        }
                        """, MediaType.APPLICATION_JSON));

        CreateAccountResponse response = provider.createAccount(CreateAccountRequest.builder()
                .firstName("Ada")
                .lastName("Okafor")
                .phone("+2348011112222")
                .email("ada@tranzfa.io")
                .bvnOrNin("22233344455")
                .currency("NGN")
                .build());

        assertThat(response.accountNumber()).isEqualTo("3019283746");
        assertThat(response.externalCustomerId()).isEqualTo("ob_cif_889");
        assertThat(response.externalAccountId()).isEqualTo("ob_acct_101");
        assertThat(response.tierLevel()).isEqualTo(2);
        mockServer.verify();
    }

    @Test
    @DisplayName("Should resolve name enquiry and dispatch transfer via Oreban CBS")
    void shouldResolveNameAndTransfer() {
        mockServer.expect(requestTo("https://sandbox.oreban.ng/api/v1/transfers/name-enquiry"))
                .andRespond(withSuccess("""
                        {"data": {"accountName": "CHUKWUMA EZE", "bvnMasked": "222******90", "sessionId": "000013999"}}
                        """, MediaType.APPLICATION_JSON));
        mockServer.expect(requestTo("https://sandbox.oreban.ng/api/v1/transfers"))
                .andRespond(withSuccess("""
                        {"data": {"status": "COMPLETED", "externalReference": "OB-TX-55", "sessionId": "000013888", "feeMinor": 1075, "responseCode": "00", "message": "Approved"}}
                        """, MediaType.APPLICATION_JSON));

        NameEnquiryResponse enquiry = provider.resolveAccountName(new NameEnquiryRequest("058", "0123456789"));
        assertThat(enquiry.accountName()).isEqualTo("CHUKWUMA EZE");
        assertThat(enquiry.bvnMasked()).isEqualTo("222******90");

        ProviderTransferResponse transfer = provider.executeTransfer(ProviderTransferRequest.builder()
                .idempotencyKey("idem-1")
                .reference("TZF-1")
                .sourceAccountNumber("3019283746")
                .destinationBankCode("058")
                .destinationAccountNumber("0123456789")
                .amountMinor(500_000L)
                .currency("NGN")
                .narration("Invoice")
                .build());

        assertThat(transfer.status()).isEqualTo("COMPLETED");
        assertThat(transfer.externalReference()).isEqualTo("OB-TX-55");
        assertThat(transfer.feeMinor()).isEqualTo(1075L);
        mockServer.verify();
    }

    @Test
    @DisplayName("Should fail closed when Oreban baseUrl or apiKey is missing")
    void shouldFailClosedWhenUnconfigured() {
        OrebanProperties emptyProps = new OrebanProperties(
                "", "", "", "", "", "090999", "Tranzfa",
                "/a", "/b", "/c", "/d", "/e", "/f", 10, 25);
        OrebanBankingProvider unconfigured = new OrebanBankingProvider(
                emptyProps, RestClient.create(), new ObjectMapper());

        assertThatThrownBy(() -> unconfigured.resolveAccountName(new NameEnquiryRequest("058", "0123456789")))
                .isInstanceOf(BankingProviderException.class)
                .hasMessageContaining("not configured");
    }
}
