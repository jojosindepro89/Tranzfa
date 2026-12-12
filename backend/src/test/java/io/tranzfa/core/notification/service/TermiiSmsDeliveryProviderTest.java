package io.tranzfa.core.notification.service;

import io.tranzfa.core.config.SmsProperties;
import io.tranzfa.core.notification.service.impl.TermiiSmsDeliveryProvider;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;

import java.util.Set;

import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.jsonPath;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.method;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withStatus;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;

class TermiiSmsDeliveryProviderTest {

    @Test
    @DisplayName("Should normalize local Nigerian phone numbers and send Termii SMS payload")
    void shouldNormalizeMsisdnAndDispatchTermiiSms() {
        SmsProperties props = SmsProperties.forSms(
                "termii",
                "https://v3.api.termii.com",
                "tlv_sample_key",
                "N-Alert",
                "generic",
                true,
                Set.of("transaction", "security", "account"));

        RestClient.Builder builder = RestClient.builder().baseUrl("https://v3.api.termii.com");
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        TermiiSmsDeliveryProvider provider = new TermiiSmsDeliveryProvider(props, builder.build());

        server.expect(requestTo("https://v3.api.termii.com/api/sms/send"))
                .andExpect(method(HttpMethod.POST))
                .andExpect(jsonPath("$.to").value("2348031234567"))
                .andExpect(jsonPath("$.from").value("N-Alert"))
                .andExpect(jsonPath("$.channel").value("generic"))
                .andExpect(jsonPath("$.type").value("plain"))
                .andExpect(jsonPath("$.api_key").value("tlv_sample_key"))
                .andExpect(jsonPath("$.sms").value("Tranzfa - Account Credited: 10,000 NGN"))
                .andRespond(withSuccess("{\"code\":\"ok\",\"message\":\"Successfully Sent\"}", MediaType.APPLICATION_JSON));

        provider.sendSms("08031234567", "Tranzfa - Account Credited: 10,000 NGN");
        server.verify();
    }

    @Test
    @DisplayName("Should surface safe Termii error message when gateway rejects delivery")
    void shouldIncludeSafeTermiiErrorMessageOnRejection() {
        SmsProperties props = SmsProperties.forSms(
                "termii",
                "https://v3.api.termii.com",
                "tlv_sample_key",
                "Tranzfa",
                "dnd",
                true,
                Set.of("transaction"));

        RestClient.Builder builder = RestClient.builder().baseUrl("https://v3.api.termii.com");
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        TermiiSmsDeliveryProvider provider = new TermiiSmsDeliveryProvider(props, builder.build());

        server.expect(requestTo("https://v3.api.termii.com/api/sms/send"))
                .andRespond(withStatus(HttpStatus.BAD_REQUEST)
                        .contentType(MediaType.APPLICATION_JSON)
                        .body("{\"message\":\"ApplicationSenderId not found for From field\"}"));

        assertThatThrownBy(() -> provider.sendSms("+2348031234567", "Hello"))
                .isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("ApplicationSenderId not found");
        server.verify();
    }

    @Test
    @DisplayName("Should dispatch WhatsApp OTP via Termii whatsapp_otp channel")
    void shouldDispatchWhatsAppOtpViaTermii() {
        SmsProperties props = new SmsProperties(
                "termii",
                "https://v3.api.termii.com",
                "tlv_sample_key",
                "Tranzfa",
                "dnd",
                true,
                Set.of("transaction"),
                true,
                "whatsapp_otp",
                "",
                "",
                "",
                false,
                "",
                "");

        RestClient.Builder builder = RestClient.builder().baseUrl("https://v3.api.termii.com");
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        TermiiSmsDeliveryProvider provider = new TermiiSmsDeliveryProvider(props, builder.build());

        server.expect(requestTo("https://v3.api.termii.com/api/sms/send"))
                .andExpect(method(HttpMethod.POST))
                .andExpect(jsonPath("$.to").value("2348031234567"))
                .andExpect(jsonPath("$.channel").value("whatsapp_otp"))
                .andExpect(jsonPath("$.sms").value("482910"))
                .andRespond(withSuccess("{\"code\":\"ok\"}", MediaType.APPLICATION_JSON));

        provider.sendWhatsAppOtp("+2348031234567", "482910", "Fallback text");
        server.verify();
    }

    @Test
    @DisplayName("Should dispatch Email notification via Termii template API when enabled")
    void shouldDispatchEmailNotificationViaTermii() {
        SmsProperties props = new SmsProperties(
                "termii",
                "https://v3.api.termii.com",
                "tlv_sample_key",
                "Tranzfa",
                "dnd",
                true,
                Set.of("transaction"),
                false,
                "whatsapp_otp",
                "",
                "",
                "",
                true,
                "cfg_email_1",
                "tpl_email_1");

        RestClient.Builder builder = RestClient.builder().baseUrl("https://v3.api.termii.com");
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        TermiiSmsDeliveryProvider provider = new TermiiSmsDeliveryProvider(props, builder.build());

        server.expect(requestTo("https://v3.api.termii.com/api/templates/send-email"))
                .andExpect(method(HttpMethod.POST))
                .andExpect(jsonPath("$.email").value("jbassey96@gmail.com"))
                .andExpect(jsonPath("$.email_configuration_id").value("cfg_email_1"))
                .andExpect(jsonPath("$.template_id").value("tpl_email_1"))
                .andRespond(withSuccess("{\"code\":\"ok\"}", MediaType.APPLICATION_JSON));

        provider.sendEmailNotification(
                "jbassey96@gmail.com",
                "Tranzfa - Transfer Successful",
                "Transfer settled.",
                "Joseph Bassey");
        server.verify();
    }

    @Test
    @DisplayName("Should dispatch Voice OTP via Termii /api/sms/otp/call without Sender ID")
    void shouldDispatchVoiceOtpViaTermii() {
        SmsProperties props = SmsProperties.forSms(
                "termii",
                "https://v3.api.termii.com",
                "tlv_sample_key",
                "Tranzfa",
                "dnd",
                true,
                Set.of("transaction"));

        RestClient.Builder builder = RestClient.builder().baseUrl("https://v3.api.termii.com");
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        TermiiSmsDeliveryProvider provider = new TermiiSmsDeliveryProvider(props, builder.build());

        server.expect(requestTo("https://v3.api.termii.com/api/sms/otp/call"))
                .andExpect(method(HttpMethod.POST))
                .andExpect(jsonPath("$.phone_number").value("2348031234567"))
                .andExpect(jsonPath("$.code").value(482910))
                .andExpect(jsonPath("$.from").doesNotExist())
                .andRespond(withSuccess("{\"code\":\"ok\"}", MediaType.APPLICATION_JSON));

        provider.sendVoiceOtp("+2348031234567", "482910", "Voice OTP 482910");
        server.verify();
    }

    @Test
    @DisplayName("Should format clear actionable message when Termii rejects unapproved Sender ID")
    void shouldTranslateUnapprovedSenderIdMessage() {
        SmsProperties props = SmsProperties.forSms(
                "termii",
                "https://v3.api.termii.com",
                "tlv_sample_key",
                "Tranzfa",
                "dnd",
                true,
                Set.of("transaction"));

        RestClient.Builder builder = RestClient.builder().baseUrl("https://v3.api.termii.com");
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        TermiiSmsDeliveryProvider provider = new TermiiSmsDeliveryProvider(props, builder.build());

        server.expect(requestTo("https://v3.api.termii.com/api/sms/send"))
                .andRespond(withStatus(HttpStatus.UNPROCESSABLE_ENTITY)
                        .contentType(MediaType.APPLICATION_JSON)
                        .body("{\"message\":\"SENDER_ID_NOT_APPROVED: sender ID 'Tranzfa' is not registered\"}"));

        assertThatThrownBy(() -> provider.sendSms("+2348031234567", "Hello"))
                .isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("accounts.termii.com");
        server.verify();
    }
}
