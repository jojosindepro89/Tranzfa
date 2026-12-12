package io.tranzfa.core.auth.service.impl;

import io.tranzfa.core.auth.model.entity.Identity;
import io.tranzfa.core.auth.model.entity.OtpToken;
import io.tranzfa.core.auth.model.enums.OtpChannel;
import io.tranzfa.core.auth.model.enums.OtpPurpose;
import io.tranzfa.core.auth.repository.OtpTokenRepository;
import io.tranzfa.core.auth.service.OtpService;
import io.tranzfa.core.common.exception.UnauthorizedException;
import io.tranzfa.core.common.util.CodeGenerationUtil;
import io.tranzfa.core.config.AppProperties;
import io.tranzfa.core.notification.service.SmsDeliveryProvider;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.apache.commons.lang3.StringUtils;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.time.temporal.ChronoUnit;

@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = "app.otp.mock-mode", havingValue = "false", matchIfMissing = true)
public class OtpServiceImpl implements OtpService {

    private final OtpTokenRepository otpTokenRepository;
    private final AppProperties appProperties;
    private final ObjectProvider<SmsDeliveryProvider> smsDeliveryProvider;

    @Override
    @Transactional
    public OtpToken generateAndSendOtp(String recipient, OtpPurpose purpose, OtpChannel channel, Identity identity) {
        SmsDeliveryProvider smsProvider = smsDeliveryProvider.getIfAvailable();
        if (smsProvider == null) {
            log.error("OTP delivery requested without configured SMS provider (purpose={}, channel={})", purpose, channel);
            throw new IllegalStateException("OTP delivery provider is not configured. Configure SMS_PROVIDER=termii and TERMII_API_KEY.");
        }

        int expiryMinutes = appProperties.otp() != null && appProperties.otp().expiryMinutes() > 0
                ? appProperties.otp().expiryMinutes()
                : 5;

        String code = CodeGenerationUtil.generate6DigitOtp();
        OtpToken token = OtpToken.builder()
                .identity(identity)
                .recipient(recipient.trim())
                .otpCode(code)
                .purpose(purpose)
                .channel(channel != null ? channel : OtpChannel.SMS)
                .expiryTime(Instant.now().plus(expiryMinutes, ChronoUnit.MINUTES))
                .isVerified(false)
                .build();

        OtpToken saved = otpTokenRepository.save(token);

        String smsText = String.format(
                "Your Tranzfa verification code is %s. Valid for %d minutes. Never share this code with anyone.",
                code, expiryMinutes);
        OtpChannel effectiveChannel = channel != null ? channel : OtpChannel.SMS;
        switch (effectiveChannel) {
            case WHATSAPP -> smsProvider.sendWhatsAppOtp(recipient.trim(), code, smsText);
            case VOICE -> smsProvider.sendVoiceOtp(recipient.trim(), code, smsText);
            case EMAIL -> smsProvider.sendEmailOtp(recipient.trim(), code);
            default -> smsProvider.sendSms(recipient.trim(), smsText);
        }

        log.info("OTP challenge persisted and dispatched for purpose {} via {}.", purpose, effectiveChannel);
        return saved;
    }

    @Override
    @Transactional
    public boolean verifyOtp(String recipient, String otpCode, OtpPurpose purpose) {
        if (StringUtils.isBlank(otpCode)) {
            throw new UnauthorizedException("Verification code is required.");
        }

        OtpToken token = otpTokenRepository
                .findTopByRecipientAndPurposeAndIsVerifiedFalseOrderByCreatedOnDesc(recipient.trim(), purpose)
                .orElseThrow(() -> new UnauthorizedException("No active verification code found. Please request a new code."));

        if (token.isExpired()) {
            throw new UnauthorizedException("Verification code has expired. Please request a new code.");
        }

        boolean matches = MessageDigest.isEqual(
                otpCode.trim().getBytes(StandardCharsets.UTF_8),
                token.getOtpCode().trim().getBytes(StandardCharsets.UTF_8));

        if (!matches) {
            throw new UnauthorizedException("Invalid verification code. Please check and try again.");
        }

        token.setVerified(true);
        otpTokenRepository.save(token);
        log.info("OTP challenge verified for purpose {}.", purpose);
        return true;
    }
}
