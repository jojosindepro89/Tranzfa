package io.tranzfa.core.ai.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import io.tranzfa.core.ai.dto.AiChatAttachment;
import io.tranzfa.core.ai.dto.AiChatMessage;
import io.tranzfa.core.ai.dto.AiChatRequest;
import io.tranzfa.core.ai.dto.AiChatResponse;
import io.tranzfa.core.ai.dto.AiDataConsentRequest;
import io.tranzfa.core.ai.dto.AiDataConsentResponse;
import io.tranzfa.core.ai.dto.AiInsightResponse;
import io.tranzfa.core.ai.dto.AiInvoiceDraftRequest;
import io.tranzfa.core.ai.dto.AiInvoiceDraftResponse;
import io.tranzfa.core.ai.model.entity.AiDataConsent;
import io.tranzfa.core.ai.repository.AiDataConsentRepository;
import io.tranzfa.core.auth.dto.UserProfileResponse;
import io.tranzfa.core.auth.model.entity.Identity;
import io.tranzfa.core.auth.model.enums.KycTier;
import io.tranzfa.core.auth.service.AuthService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.content;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.header;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.method;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withStatus;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;

@ExtendWith(MockitoExtension.class)
class AiAssistantServiceTest {

    @Mock
    private AuthService authService;

    @Mock
    private AiDataConsentRepository consentRepository;

    private MockRestServiceServer server;
    private AiAssistantService service;
    private Identity identity;

    @BeforeEach
    void setUp() {
        RestClient.Builder builder = RestClient.builder().baseUrl("https://api.openai.com/v1");
        server = MockRestServiceServer.bindTo(builder).build();
        RestClient client = builder.build();

        service = new AiAssistantService(
                client,
                new ObjectMapper(),
                authService,
                consentRepository,
                "sk-test-1234",
                "gpt-4.1-mini",
                true
        );

        identity = new Identity();
        identity.setId(42L);
    }

    @Test
    @DisplayName("Chat uses gpt-4.1-mini, redacts secrets, and omits account snapshot without consent")
    void chatRedactsSecretsAndOmitsUnconsentedSnapshot() {
        when(consentRepository.findByIdentity_Id(42L)).thenReturn(Optional.empty());

        server.expect(requestTo("https://api.openai.com/v1/responses"))
                .andExpect(method(HttpMethod.POST))
                .andExpect(header(HttpHeaders.AUTHORIZATION, "Bearer sk-test-1234"))
                .andExpect(content().string(containsString("\"model\":\"gpt-4.1-mini\"")))
                .andExpect(content().string(containsString("pin: [REDACTED]")))
                .andExpect(content().string(containsString("[REDACTED NUMBER]")))
                .andExpect(content().string(not(containsString("secretPin99"))))
                .andExpect(content().string(not(containsString("availableBalanceNgn"))))
                .andRespond(withSuccess(
                        """
                        {"output":[{"content":[{"type":"output_text","text":"Try the 50 30 20 Naira rule."}]}]}
                        """,
                        MediaType.APPLICATION_JSON
                ));

        AiChatRequest request = new AiChatRequest(
                "My pin: secretPin99 and account 0123456789 help me budget",
                List.of(new AiChatMessage("user", "Hi")),
                Map.of("activeCurrency", "NGN")
        );

        AiChatResponse response = service.chat(identity, request);

        assertThat(response.success()).isTrue();
        assertThat(response.reply()).isEqualTo("Try the 50 30 20 Naira rule.");
        verify(authService, never()).getCurrentUserProfile(any());
        server.verify();
    }

    @Test
    @DisplayName("Chat attaches verified server balance and allowlisted redacted context when opted in")
    void chatIncludesVerifiedSnapshotWithConsent() {
        AiDataConsent consent = AiDataConsent.builder()
                .identity(identity)
                .accountDataAllowed(true)
                .noticeVersion(AiAssistantService.CONSENT_NOTICE_VERSION)
                .build();
        when(consentRepository.findByIdentity_Id(42L)).thenReturn(Optional.of(consent));
        when(authService.getCurrentUserProfile(identity)).thenReturn(
                UserProfileResponse.builder()
                        .primaryAccountBalance(new BigDecimal("250000.00"))
                        .effectiveDailyLimit(new BigDecimal("500000.00"))
                        .kycTier(KycTier.TIER_2)
                        .build()
        );

        server.expect(requestTo("https://api.openai.com/v1/responses"))
                .andExpect(method(HttpMethod.POST))
                .andExpect(content().string(containsString("availableBalanceNgn")))
                .andExpect(content().string(containsString("250000.00")))
                .andExpect(content().string(containsString("billSummary")))
                .andExpect(content().string(not(containsString("disallowedSecretField"))))
                .andRespond(withSuccess(
                        """
                        {"output":[{"content":[{"type":"output_text","text":"You have ₦250,000 available."}]}]}
                        """,
                        MediaType.APPLICATION_JSON
                ));

        AiChatRequest request = new AiChatRequest(
                "What can I transfer today?",
                List.of(),
                Map.of("billSummary", "₦5,000 in 2 bills", "disallowedSecretField", "ignore")
        );

        AiChatResponse response = service.chat(identity, request);

        assertThat(response.success()).isTrue();
        assertThat(response.reply()).contains("250,000");
        server.verify();
    }

    @Test
    @DisplayName("Chat surfaces clear auth failure message when OpenAI returns 401")
    void chatMapsOpenAiUnauthorizedError() {
        when(consentRepository.findByIdentity_Id(42L)).thenReturn(Optional.empty());

        server.expect(requestTo("https://api.openai.com/v1/responses"))
                .andRespond(withStatus(HttpStatus.UNAUTHORIZED).body("{\"error\":{\"message\":\"Invalid API key\"}}"));

        AiChatResponse response = service.chat(identity, new AiChatRequest("Hello", List.of()));

        assertThat(response.success()).isFalse();
        assertThat(response.message()).contains("OPENAI_API_KEY");
        server.verify();
    }

    @Test
    @DisplayName("Insights parses OpenAI structured JSON when consented")
    void insightsReturnsParsedJsonWithConsent() {
        AiDataConsent consent = AiDataConsent.builder()
                .identity(identity)
                .accountDataAllowed(true)
                .noticeVersion(AiAssistantService.CONSENT_NOTICE_VERSION)
                .build();
        when(consentRepository.findByIdentity_Id(42L)).thenReturn(Optional.of(consent));
        when(authService.getCurrentUserProfile(identity)).thenReturn(
                UserProfileResponse.builder()
                        .primaryAccountBalance(new BigDecimal("180000.00"))
                        .effectiveDailyLimit(new BigDecimal("300000.00"))
                        .kycTier(KycTier.TIER_2)
                        .build()
        );

        server.expect(requestTo("https://api.openai.com/v1/responses"))
                .andRespond(withSuccess(
                        """
                        {"output":[{"content":[{"type":"output_text","text":"{\\"badge\\":\\"CASH FLOW\\",\\"headline\\":\\"Naira buffer looks healthy\\",\\"highlightValue\\":\\"₦180,000\\",\\"summary\\":\\"Your NGN balance gives strong room above this week bills.\\",\\"recommendation\\":\\"Move ₦30,000 into a Yield Vault.\\",\\"actionRoute\\":\\"yield\\"}"}]}]}
                        """,
                        MediaType.APPLICATION_JSON
                ));

        AiInsightResponse insight = service.insights(identity, Map.of("activeCurrency", "NGN"));

        assertThat(insight.success()).isTrue();
        assertThat(insight.headline()).isEqualTo("Naira buffer looks healthy");
        assertThat(insight.highlightValue()).isEqualTo("₦180,000");
        assertThat(insight.actionRoute()).isEqualTo("yield");
        server.verify();
    }

    @Test
    @DisplayName("Consent updates persist opt in choice")
    void setConsentPersistsChoice() {
        when(consentRepository.findByIdentity_Id(42L)).thenReturn(Optional.empty());
        when(consentRepository.save(any(AiDataConsent.class))).thenAnswer(inv -> inv.getArgument(0));

        AiDataConsentResponse saved = service.setConsent(identity, new AiDataConsentRequest(true));

        assertThat(saved.approved()).isTrue();
        assertThat(saved.noticeVersion()).isEqualTo(AiAssistantService.CONSENT_NOTICE_VERSION);
    }

    @Test
    @DisplayName("Chat removes markdown asterisks and converts star bullets cleanly")
    void chatStripsAsterisksFromModelReplies() {
        when(consentRepository.findByIdentity_Id(42L)).thenReturn(Optional.empty());
        server.expect(requestTo("https://api.openai.com/v1/responses"))
                .andRespond(withSuccess(
                        """
                        {"output":[{"content":[{"type":"output_text","text":"**Budget Plan**\\n* Save 20% first\\n* Track *daily* power"}]}]}
                        """,
                        MediaType.APPLICATION_JSON
                ));

        AiChatResponse response = service.chat(identity, new AiChatRequest("Budget tips", List.of()));

        assertThat(response.success()).isTrue();
        assertThat(response.reply()).doesNotContain("*");
        assertThat(response.reply()).contains("Budget Plan");
        assertThat(response.reply()).contains("• Save 20% first");
        assertThat(response.reply()).contains("• Track daily power");
        server.verify();
    }

    @Test
    @DisplayName("Chat supports image and PDF attachments using input_image and input_file")
    void chatSendsImageAndPdfAttachmentsToResponsesApi() {
        when(consentRepository.findByIdentity_Id(42L)).thenReturn(Optional.empty());
        server.expect(requestTo("https://api.openai.com/v1/responses"))
                .andExpect(content().string(containsString("\"type\":\"input_image\"")))
                .andExpect(content().string(containsString("\"type\":\"input_file\"")))
                .andExpect(content().string(containsString("statement.pdf")))
                .andRespond(withSuccess(
                        """
                        {"output":[{"content":[{"type":"output_text","text":"Reviewed your receipt and PDF statement."}]}]}
                        """,
                        MediaType.APPLICATION_JSON
                ));

        AiChatRequest request = new AiChatRequest(
                "Explain these attachments",
                List.of(),
                null,
                List.of(
                        new AiChatAttachment("receipt.png", "image/png", "AQID"),
                        new AiChatAttachment("statement.pdf", "application/pdf", "JVBERi0xLjQ=")
                )
        );

        AiChatResponse response = service.chat(identity, request);

        assertThat(response.success()).isTrue();
        assertThat(response.reply()).isEqualTo("Reviewed your receipt and PDF statement.");
        server.verify();
    }

    @Test
    @DisplayName("Chat system instructions strictly restrict AI to Tranzfa Digital Bank and app support")
    void chatInstructionsEnforceBankingAndAppScope() {
        when(consentRepository.findByIdentity_Id(42L)).thenReturn(Optional.empty());
        server.expect(requestTo("https://api.openai.com/v1/responses"))
                .andExpect(content().string(containsString("STRICT DOMAIN SCOPE")))
                .andExpect(content().string(containsString("STRICT OFF TOPIC REFUSAL")))
                .andExpect(content().string(containsString("Tranzfa Digital Bank")))
                .andRespond(withSuccess(
                        """
                        {"output":[{"content":[{"type":"output_text","text":"I can only assist with Tranzfa Digital Bank, banking, and app support."}]}]}
                        """,
                        MediaType.APPLICATION_JSON
                ));

        AiChatResponse response = service.chat(identity, new AiChatRequest("Tell me a joke", List.of()));

        assertThat(response.success()).isTrue();
        assertThat(response.reply()).contains("Tranzfa Digital Bank");
        server.verify();
    }

    @Test
    @DisplayName("Invoice draft uses OpenAI responses API, redacts sensitive numbers, and parses itemized items")
    void draftInvoiceCallsOpenAiAndParsesItems() {
        server.expect(requestTo("https://api.openai.com/v1/responses"))
                .andExpect(method(HttpMethod.POST))
                .andExpect(header(HttpHeaders.AUTHORIZATION, "Bearer sk-test-1234"))
                .andExpect(content().string(containsString("[REDACTED NUMBER]")))
                .andExpect(content().string(not(containsString("0123456789"))))
                .andRespond(withSuccess(
                        """
                        {"output":[{"content":[{"type":"output_text","text":"{\\"title\\":\\"Website Design\\",\\"customerName\\":\\"Tunde Adeyemi\\",\\"customerContact\\":\\"tunde@example.ng\\",\\"dueDays\\":3,\\"notes\\":\\"Payable via NUBAN\\",\\"items\\":[{\\"description\\":\\"UI Design\\",\\"quantity\\":2,\\"unitPrice\\":42500}]}"}]}]}
                        """,
                        MediaType.APPLICATION_JSON
                ));

        AiInvoiceDraftResponse response = service.draftInvoice(
                new AiInvoiceDraftRequest("UI design for Tunde account 0123456789, 2 pages at 42500 each", "Ada Studios")
        );

        assertThat(response.success()).isTrue();
        assertThat(response.source()).isEqualTo("ai");
        assertThat(response.customerName()).isEqualTo("Tunde Adeyemi");
        assertThat(response.dueDays()).isEqualTo(3);
        assertThat(response.items()).hasSize(1);
        assertThat(response.items().get(0).description()).isEqualTo("UI Design");
        assertThat(response.items().get(0).quantity()).isEqualTo(2);
        assertThat(response.items().get(0).unitPrice()).isEqualTo(42500.0);
        server.verify();
    }
}
