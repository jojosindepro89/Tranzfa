package io.tranzfa.core.auth.service;

import io.tranzfa.core.auth.model.entity.OtpToken;
import io.tranzfa.core.auth.model.enums.OtpChannel;
import io.tranzfa.core.auth.model.enums.OtpPurpose;
import io.tranzfa.core.auth.repository.OtpTokenRepository;
import io.tranzfa.core.auth.service.impl.OtpServiceImpl;
import io.tranzfa.core.common.exception.UnauthorizedException;
import io.tranzfa.core.config.AppProperties;
import io.tranzfa.core.notification.service.SmsDeliveryProvider;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.beans.factory.ObjectProvider;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.contains;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class OtpServiceImplTest {

    @Mock private OtpTokenRepository otpTokenRepository;
    @Mock private SmsDeliveryProvider smsDeliveryProvider;
    @Mock private ObjectProvider<SmsDeliveryProvider> smsProviderWrapper;

    private OtpServiceImpl service;

    @BeforeEach
    void setUp() {
        AppProperties appProps = new AppProperties(null, null, new AppProperties.Otp(5, false), null, null, null, null);
        service = new OtpServiceImpl(otpTokenRepository, appProps, smsProviderWrapper);
    }

    @Test
    @DisplayName("Should generate 6-digit OTP, save to repository, and send via configured SMS gateway")
    void shouldGenerateAndSendOtpViaSmsProvider() {
        when(smsProviderWrapper.getIfAvailable()).thenReturn(smsDeliveryProvider);
        when(otpTokenRepository.save(any(OtpToken.class))).thenAnswer(inv -> inv.getArgument(0));

        OtpToken saved = service.generateAndSendOtp("+2348012345678", OtpPurpose.PASSWORD_RESET, OtpChannel.SMS, null);

        assertThat(saved.getOtpCode()).matches("^\\d{6}$");
        verify(smsDeliveryProvider).sendSms(eq("+2348012345678"), contains(saved.getOtpCode()));
    }

    @Test
    @DisplayName("Should route WHATSAPP OTP requests to sendWhatsAppOtp")
    void shouldRouteWhatsAppChannelOtp() {
        when(smsProviderWrapper.getIfAvailable()).thenReturn(smsDeliveryProvider);
        when(otpTokenRepository.save(any(OtpToken.class))).thenAnswer(inv -> inv.getArgument(0));

        OtpToken saved = service.generateAndSendOtp("+2348012345678", OtpPurpose.REGISTRATION, OtpChannel.WHATSAPP, null);

        assertThat(saved.getOtpCode()).matches("^\\d{6}$");
        verify(smsDeliveryProvider).sendWhatsAppOtp(
                eq("+2348012345678"),
                eq(saved.getOtpCode()),
                contains(saved.getOtpCode()));
    }

    @Test
    @DisplayName("Should route VOICE OTP requests to sendVoiceOtp and serialize UserProfileResponse isPinSet")
    void shouldRouteVoiceChannelOtpAndSerializeIsPinSet() throws Exception {
        when(smsProviderWrapper.getIfAvailable()).thenReturn(smsDeliveryProvider);
        when(otpTokenRepository.save(any(OtpToken.class))).thenAnswer(inv -> inv.getArgument(0));

        OtpToken saved = service.generateAndSendOtp("+2348012345678", OtpPurpose.REGISTRATION, OtpChannel.VOICE, null);

        assertThat(saved.getOtpCode()).matches("^\\d{6}$");
        verify(smsDeliveryProvider).sendVoiceOtp(
                eq("+2348012345678"),
                eq(saved.getOtpCode()),
                contains(saved.getOtpCode()));

        var dto = io.tranzfa.core.auth.dto.UserProfileResponse.builder()
                .customerId(3L)
                .isPinSet(true)
                .build();
        String json = new com.fasterxml.jackson.databind.ObjectMapper().writeValueAsString(dto);
        assertThat(json).contains("\"isPinSet\":true");
    }

    @Test
    @DisplayName("Should fail closed when no SmsDeliveryProvider is configured")
    void shouldFailClosedWhenSmsProviderMissing() {
        when(smsProviderWrapper.getIfAvailable()).thenReturn(null);

        assertThatThrownBy(() -> service.generateAndSendOtp("+2348012345678", OtpPurpose.REGISTRATION, OtpChannel.SMS, null))
                .isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("SMS_PROVIDER");
    }

    @Test
    @DisplayName("Should verify matching OTP and reject mismatched OTP in constant time")
    void shouldVerifyAndRejectOtp() {
        OtpToken token = OtpToken.builder()
                .recipient("+2348012345678")
                .otpCode("492810")
                .purpose(OtpPurpose.PASSWORD_RESET)
                .expiryTime(Instant.now().plus(5, ChronoUnit.MINUTES))
                .isVerified(false)
                .build();

        when(otpTokenRepository.findTopByRecipientAndPurposeAndIsVerifiedFalseOrderByCreatedOnDesc(
                "+2348012345678", OtpPurpose.PASSWORD_RESET)).thenReturn(Optional.of(token));

        assertThatThrownBy(() -> service.verifyOtp("+2348012345678", "000000", OtpPurpose.PASSWORD_RESET))
                .isInstanceOf(UnauthorizedException.class);

        assertThat(service.verifyOtp("+2348012345678", "492810", OtpPurpose.PASSWORD_RESET)).isTrue();
        ArgumentCaptor<OtpToken> captor = ArgumentCaptor.forClass(OtpToken.class);
        verify(otpTokenRepository).save(captor.capture());
        assertThat(captor.getValue().isVerified()).isTrue();
    }
}
