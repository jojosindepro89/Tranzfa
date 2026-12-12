package io.tranzfa.core.auth.service.impl;

import io.tranzfa.core.account.model.entity.Account;
import io.tranzfa.core.account.service.AccountService;
import io.tranzfa.core.audit.service.AuditService;
import io.tranzfa.core.auth.dto.AuthTokenResponse;
import io.tranzfa.core.auth.dto.ChangePasswordRequest;
import io.tranzfa.core.auth.dto.ForgotPasswordRequest;
import io.tranzfa.core.auth.dto.InitiatePhoneRequest;
import io.tranzfa.core.auth.dto.InitiatePhoneResponse;
import io.tranzfa.core.auth.dto.LoginRequest;
import io.tranzfa.core.auth.dto.PersonalDetailsRequest;
import io.tranzfa.core.auth.dto.RefreshTokenRequest;
import io.tranzfa.core.auth.dto.ResendOtpRequest;
import io.tranzfa.core.auth.dto.ResetPasswordRequest;
import io.tranzfa.core.auth.dto.UpdateProfileRequest;
import io.tranzfa.core.auth.dto.UploadDocumentRequest;
import io.tranzfa.core.auth.dto.UserProfileResponse;
import io.tranzfa.core.auth.dto.VerifyOtpRequest;
import io.tranzfa.core.auth.dto.VerifyOtpResponse;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.model.entity.Identity;
import io.tranzfa.core.auth.model.entity.PasswordCredential;
import io.tranzfa.core.auth.model.entity.Session;
import io.tranzfa.core.auth.model.enums.IdentityType;
import io.tranzfa.core.auth.model.enums.KycTier;
import io.tranzfa.core.auth.model.enums.OtpPurpose;
import io.tranzfa.core.auth.repository.CustomerRepository;
import io.tranzfa.core.auth.repository.IdentityRepository;
import io.tranzfa.core.auth.repository.PasswordCredentialRepository;
import io.tranzfa.core.auth.repository.SessionRepository;
import io.tranzfa.core.auth.service.AuthHelper;
import io.tranzfa.core.auth.service.AuthService;
import io.tranzfa.core.auth.service.CustomerNotificationService;
import io.tranzfa.core.auth.service.JwtTokenProvider;
import io.tranzfa.core.auth.service.OtpService;
import io.tranzfa.core.auth.service.PinService;
import io.tranzfa.core.auth.strategy.LoginStrategyFactory;
import io.tranzfa.core.common.exception.ConflictException;
import io.tranzfa.core.common.exception.ResourceNotFoundException;
import io.tranzfa.core.common.exception.UnauthorizedException;
import io.tranzfa.core.common.exception.ValidationException;
import io.tranzfa.core.common.util.CodeGenerationUtil;
import io.tranzfa.core.config.AppProperties;
import io.tranzfa.core.config.CbsProperties;
import io.tranzfa.core.config.OrebanProperties;
import io.tranzfa.core.kyc.model.entity.KycVerification;
import io.tranzfa.core.kyc.repository.KycVerificationRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.apache.commons.codec.digest.DigestUtils;
import org.apache.commons.lang3.StringUtils;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;

@Slf4j
@Service
@RequiredArgsConstructor
public class AuthServiceImpl implements AuthService {

    private final IdentityRepository identityRepository;
    private final CustomerRepository customerRepository;
    private final PasswordCredentialRepository passwordCredentialRepository;
    private final AccountService accountService;
    private final KycVerificationRepository kycVerificationRepository;
    private final SessionRepository sessionRepository;
    private final OtpService otpService;
    private final PinService pinService;
    private final JwtTokenProvider jwtTokenProvider;
    private final AuthHelper authHelper;
    private final LoginStrategyFactory loginStrategyFactory;
    private final PasswordEncoder passwordEncoder;
    private final AppProperties appProperties;
    private final CbsProperties cbsProperties;
    private final OrebanProperties orebanProperties;
    private final CustomerNotificationService customerNotificationService;
    private final AuditService auditService;

    @Override
    @Transactional
    public InitiatePhoneResponse initiatePhone(InitiatePhoneRequest request) {
        String phone = request.getPhone().trim();
        if (customerRepository.existsByPhone(phone)) {
            throw new ConflictException("An account is already registered with phone number: " + phone);
        }

        otpService.generateAndSendOtp(phone, OtpPurpose.REGISTRATION, request.getChannel(), null);

        int expiryMins = appProperties.otp() != null && appProperties.otp().expiryMinutes() > 0
                ? appProperties.otp().expiryMinutes()
                : 10;

        return InitiatePhoneResponse.builder()
                .phone(phone)
                .message("Verification OTP has been sent successfully.")
                .expiresInSeconds((long) expiryMins * 60)
                .build();
    }

    @Override
    @Transactional
    public VerifyOtpResponse verifyOtp(VerifyOtpRequest request) {
        String identifier = request.getIdentifier().trim();
        String code = request.getOtpCode().trim();
        OtpPurpose purpose = request.getPurpose();

        // Login challenges are sent to the customer's phone even when the
        // login identifier was an email address. Resolve the OTP recipient
        // before verifying while keeping the submitted identifier for login.
        String otpRecipient = identifier;
        if (purpose == OtpPurpose.LOGIN_2FA || purpose == OtpPurpose.PASSWORD_RESET || purpose == OtpPurpose.PIN_RESET) {
            otpRecipient = customerRepository.findByEmailIgnoreCase(identifier)
                    .map(Customer::getPhone)
                    .orElse(identifier);
        }
        otpService.verifyOtp(otpRecipient, code, purpose);

        // 2. Dispatch action based on purpose
        switch (purpose) {
            case REGISTRATION: {
                String token = jwtTokenProvider.generateVerificationToken(identifier);
                return VerifyOtpResponse.builder()
                        .verified(true)
                        .purpose(purpose)
                        .verificationToken(token)
                        .message("Phone number verified successfully. Please continue to submit personal details.")
                        .build();
            }
            case LOGIN_2FA: {
                Identity identity = authHelper.resolveIdentity(identifier, IdentityType.CUSTOMER);
                AuthTokenResponse authTokens = authHelper.issueTokensAndCreateSession(
                        identity,
                        request.getDeviceId(),
                        request.getDeviceName(),
                        null,
                        null);
                customerNotificationService.publish(identity, "New sign-in", "A sign-in to your Tranzfa account was completed.", "security");
                return VerifyOtpResponse.builder()
                        .verified(true)
                        .purpose(purpose)
                        .authTokens(authTokens)
                        .message("Login authentication successful.")
                        .build();
            }
            case PASSWORD_RESET:
            case PIN_RESET: {
                String token = jwtTokenProvider.generateVerificationToken(otpRecipient);
                return VerifyOtpResponse.builder()
                        .verified(true)
                        .purpose(purpose)
                        .verificationToken(token)
                        .message("OTP verified successfully. Proceed to reset credentials.")
                        .build();
            }
            case TRANSFER_AUTHORIZATION: {
                return VerifyOtpResponse.builder()
                        .verified(true)
                        .purpose(purpose)
                        .message("Transaction authorization OTP verified successfully.")
                        .build();
            }
            default:
                throw new ValidationException("Unsupported OTP purpose: " + purpose);
        }
    }

    @Override
    @Transactional
    public AuthTokenResponse registerPersonalDetails(PersonalDetailsRequest request) {
        String phone = request.getPhone().trim();
        String email = request.getEmail().trim().toLowerCase();
        String bvn = StringUtils.trimToEmpty(request.getBvnOrNin());
        if (!bvn.matches("^\\d{11}$")) {
            throw new ValidationException("A valid 11-digit Bank Verification Number (BVN) is required.");
        }
        String dob = StringUtils.trimToNull(request.getDateOfBirth());
        String bvnMasked = mask11Digits(bvn);

        if (request.getVerificationToken() != null && !request.getVerificationToken().isBlank()) {
            jwtTokenProvider.validateVerificationToken(request.getVerificationToken(), phone);
        }

        if (customerRepository.existsByPhone(phone)) {
            throw new ConflictException("Phone number already registered.");
        }
        if (customerRepository.existsByEmail(email)) {
            throw new ConflictException("Email address already registered.");
        }

        // 1. Create Identity Root
        Identity identity = Identity.builder()
                .publicId(CodeGenerationUtil.generatePublicId("id_"))
                .identityType(IdentityType.CUSTOMER)
                .status("ACTIVE")
                .build();
        Identity savedIdentity = identityRepository.save(identity);

        boolean shouldProvisionAccountNow = cbsProperties == null
                || (cbsProperties.accountOpeningOnRegistration()
                    && (!"oreban".equalsIgnoreCase(cbsProperties.provider())
                        || (orebanProperties != null && StringUtils.isNotBlank(orebanProperties.baseUrl()))));

        // Never elevate tier prior to verified identity check with CBS.
        KycTier initialTier = shouldProvisionAccountNow ? KycTier.TIER_2 : KycTier.TIER_1;

        // 2. Create Customer Profile
        Customer customer = Customer.builder()
                .identity(savedIdentity)
                .firstName(request.getFirstName().trim())
                .middleName(StringUtils.trimToNull(request.getMiddleName()))
                .lastName(request.getLastName().trim())
                .email(email)
                .phone(phone)
                .dateOfBirth(dob)
                .bvnMasked(bvnMasked)
                .kycTier(initialTier)
                .marketingOptIn(request.isMarketingOptIn())
                .build();
        Customer savedCustomer = customerRepository.save(customer);

        // 3. Create Password Credential (BCrypt)
        PasswordCredential passwordCredential = PasswordCredential.builder()
                .identity(savedIdentity)
                .password(passwordEncoder.encode(request.getPassword()))
                .failedAttempts(0)
                .build();
        passwordCredentialRepository.save(passwordCredential);

        // 4. Always store BVN (+ any uploaded Nigerian ID document) for future CBS verification
        String normalizedDocType = normalizeNigerianDocType(request.getDocumentType());
        String docNumber = StringUtils.trimToNull(request.getDocumentNumber());
        String docUrl = StringUtils.trimToNull(request.getDocumentUrl());
        String docBackUrl = StringUtils.trimToNull(request.getDocumentBackUrl());
        String ninMasked = ("NATIONAL_ID".equals(normalizedDocType) && docNumber != null && docNumber.matches("^\\d{11}$"))
                ? mask11Digits(docNumber)
                : null;

        if (!shouldProvisionAccountNow || StringUtils.isNotBlank(docUrl) || StringUtils.isNotBlank(normalizedDocType)) {
            KycVerification kycRecord = KycVerification.builder()
                    .customer(savedCustomer)
                    .tierLevel(docUrl != null ? 3 : 2)
                    .bvnMasked(bvnMasked)
                    .ninMasked(ninMasked)
                    .documentType(normalizedDocType)
                    .documentNumber(docNumber)
                    .documentUrl(docUrl)
                    .documentBackUrl(docBackUrl)
                    .dateOfBirth(dob)
                    .status(docUrl != null ? "PENDING_REVIEW" : "BVN_CAPTURED")
                    .externalVerificationId("v_kyc_" + CodeGenerationUtil.generateNumericString(8))
                    .build();
            kycVerificationRepository.save(kycRecord);
        }

        // 5. Provision bank account immediately only when CBS account opening is enabled & configured.
        if (shouldProvisionAccountNow) {
            accountService.createAccount(
                    savedCustomer,
                    dob,
                    bvn);
            log.info("Customer onboarding and NUBAN allocation completed through configured banking provider.");
        } else {
            log.info("Customer registered with compulsory BVN stored (CBS account opening deferred).");
        }

        AuthTokenResponse tokens = authHelper.issueTokensAndCreateSession(savedIdentity, null, null, null, null);
        customerNotificationService.publish(savedIdentity, "Welcome to Tranzfa", "Your Tranzfa security profile is ready.", "security");
        auditService.record(savedIdentity.getId(), "CUSTOMER_REGISTERED", "IDENTITY", savedIdentity.getPublicId(),
                "Registered profile with compulsory BVN; cbsAccountOpened=" + shouldProvisionAccountNow);
        return tokens;
    }

    @Override
    @Transactional
    public UserProfileResponse uploadDocument(Identity identity, UploadDocumentRequest request) {
        Customer customer = customerRepository.findByIdentityId(identity.getId())
                .orElseThrow(() -> new ResourceNotFoundException("Customer profile not found."));

        String normalizedDocType = normalizeNigerianDocType(request.getDocumentType());
        if (normalizedDocType == null) {
            throw new ValidationException("Select a valid Nigerian ID type (NIN, Passport, Driver's License, or Voter's Card).");
        }
        String docNumber = StringUtils.trimToNull(request.getDocumentNumber());
        String docUrl = StringUtils.trimToNull(request.getDocumentUrl());
        if (docUrl == null) {
            throw new ValidationException("Document front image or file is required.");
        }
        String bvnInput = StringUtils.trimToNull(request.getBvnOrNin());
        String bvnMasked = customer.getBvnMasked();
        if (bvnInput != null && bvnInput.matches("^\\d{11}$")) {
            bvnMasked = mask11Digits(bvnInput);
            customer.setBvnMasked(bvnMasked);
        }
        String dob = StringUtils.firstNonBlank(StringUtils.trimToNull(request.getDateOfBirth()), customer.getDateOfBirth());
        if (dob != null && customer.getDateOfBirth() == null) {
            customer.setDateOfBirth(dob);
        }
        customerRepository.save(customer);

        String ninMasked = ("NATIONAL_ID".equals(normalizedDocType) && docNumber != null && docNumber.matches("^\\d{11}$"))
                ? mask11Digits(docNumber)
                : null;

        KycVerification kyc = KycVerification.builder()
                .customer(customer)
                .tierLevel(3)
                .bvnMasked(bvnMasked)
                .ninMasked(ninMasked)
                .documentType(normalizedDocType)
                .documentNumber(docNumber)
                .documentUrl(docUrl)
                .documentBackUrl(StringUtils.trimToNull(request.getDocumentBackUrl()))
                .dateOfBirth(dob)
                .status("PENDING_REVIEW")
                .externalVerificationId("v_doc_" + CodeGenerationUtil.generateNumericString(8))
                .build();
        kycVerificationRepository.save(kyc);

        log.info("Customer ID {} submitted KYC document (type={}) for CBS verification. Status: PENDING_REVIEW.",
                customer.getId(), normalizedDocType);
        return authHelper.buildUserProfile(identity);
    }

    private String mask11Digits(String value) {
        if (value == null || value.length() < 6) {
            return "***********";
        }
        return value.substring(0, 3) + "*****" + value.substring(value.length() - 3);
    }

    private String normalizeNigerianDocType(String rawType) {
        if (StringUtils.isBlank(rawType)) {
            return null;
        }
        String normalized = rawType.trim().toUpperCase().replace("'", "").replace(" ", "_").replace("-", "_");
        return switch (normalized) {
            case "NIN", "NATIONAL_ID", "NIN_SLIP" -> "NATIONAL_ID";
            case "PASSPORT", "INTERNATIONAL_PASSPORT" -> "PASSPORT";
            case "DRIVER_LICENSE", "DRIVERS_LICENSE" -> "DRIVERS_LICENSE";
            case "VOTER_CARD", "VOTERS_CARD", "PVC" -> "VOTERS_CARD";
            default -> normalized;
        };
    }

    @Override
    @Transactional
    public AuthTokenResponse login(LoginRequest request) {
        var strategy = loginStrategyFactory.getStrategy(request.getLoginMethod());
        AuthTokenResponse response = strategy.authenticate(request);
        if (!response.isRequiresOtp() && response.getAccessToken() != null && response.getUser() != null) {
            identityRepository.findById(response.getUser().getIdentityId()).ifPresent(identity ->
                    customerNotificationService.publish(identity, "New sign-in", "A sign-in to your Tranzfa account was completed.", "security"));
        }
        return response;
    }

    @Override
    @Transactional
    public AuthTokenResponse refreshToken(RefreshTokenRequest request) {
        String refreshToken = request.getRefreshToken().trim();
        Long tokenIdentityId = jwtTokenProvider.getRefreshTokenIdentityId(refreshToken);
        String hash = DigestUtils.sha256Hex(refreshToken);

        Session session = sessionRepository.findByRefreshTokenAndRevokedAtIsNull(hash)
                .orElseThrow(() -> new UnauthorizedException("Invalid or revoked refresh token. Please sign in again."));

        if (!tokenIdentityId.equals(session.getIdentity().getId())) {
            throw new UnauthorizedException("Refresh token does not match its session.");
        }

        if (session.isExpired()) {
            throw new UnauthorizedException("Session has expired. Please sign in again.");
        }

        // Revoke current session
        session.setRevokedAt(Instant.now());
        sessionRepository.save(session);

        // Issue new token and session
        return authHelper.issueTokensAndCreateSession(
                session.getIdentity(),
                session.getDeviceId(),
                session.getDeviceName(),
                session.getIpAddress(),
                session.getUserAgent());
    }

    @Override
    @Transactional
    public void logout(Identity identity, String refreshToken) {
        if (StringUtils.isNotBlank(refreshToken)) {
            String hash = DigestUtils.sha256Hex(refreshToken.trim());
            sessionRepository.findByRefreshTokenAndRevokedAtIsNull(hash)
                    .ifPresent(s -> {
                        s.setRevokedAt(Instant.now());
                        sessionRepository.save(s);
                    });
        } else {
            List<Session> activeSessions = sessionRepository.findAllByIdentityIdAndRevokedAtIsNull(identity.getId());
            activeSessions.forEach(s -> s.setRevokedAt(Instant.now()));
            sessionRepository.saveAll(activeSessions);
        }
        log.info("Logged out session(s) for identity ID: {}", identity.getId());
    }

    @Override
    @Transactional(readOnly = true)
    public UserProfileResponse getCurrentUserProfile(Identity identity) {
        return authHelper.buildUserProfile(identity);
    }

    @Override
    @Transactional
    public InitiatePhoneResponse initiatePasswordReset(ForgotPasswordRequest request) {
        String identifier = request.getIdentifier().trim();
        int expiryMins = appProperties.otp() != null && appProperties.otp().expiryMinutes() > 0
                ? appProperties.otp().expiryMinutes()
                : 5;

        customerRepository.findByIdentifier(identifier).ifPresent(customer -> {
            otpService.generateAndSendOtp(
                    customer.getPhone(),
                    OtpPurpose.PASSWORD_RESET,
                    request.getChannel(),
                    customer.getIdentity());
            auditService.record(
                    customer.getIdentity().getId(),
                    "PASSWORD_RESET_OTP_SENT",
                    "IDENTITY",
                    customer.getIdentity().getPublicId(),
                    "Password reset OTP dispatched via " + (request.getChannel() != null ? request.getChannel() : "SMS"));
        });

        return InitiatePhoneResponse.builder()
                .phone(identifier)
                .message("If an active account matches that identifier, a verification code has been sent.")
                .expiresInSeconds((long) expiryMins * 60)
                .build();
    }

    @Override
    @Transactional
    public void resetPassword(ResetPasswordRequest request) {
        if (!request.getNewPassword().equals(request.getConfirmPassword())) {
            throw new ValidationException("Password and confirmation password do not match.");
        }

        Customer customer = customerRepository.findByIdentifier(request.getIdentifier().trim())
                .orElseThrow(() -> new UnauthorizedException("Unable to verify reset request."));
        Identity identity = customer.getIdentity();

        jwtTokenProvider.validateVerificationToken(request.getVerificationToken(), customer.getPhone());

        PasswordCredential credential = passwordCredentialRepository.findByIdentityId(identity.getId())
                .orElseGet(() -> PasswordCredential.builder().identity(identity).build());
        credential.setPassword(passwordEncoder.encode(request.getNewPassword()));
        credential.setFailedAttempts(0);
        credential.setLockedUntil(null);
        passwordCredentialRepository.save(credential);

        List<Session> activeSessions = sessionRepository.findAllByIdentityIdAndRevokedAtIsNull(identity.getId());
        if (!activeSessions.isEmpty()) {
            Instant now = Instant.now();
            activeSessions.forEach(s -> s.setRevokedAt(now));
            sessionRepository.saveAll(activeSessions);
        }

        customerNotificationService.publish(identity, "Password Changed",
                "Your Tranzfa sign-in password was recently updated.", "security");
        auditService.record(identity.getId(), "PASSWORD_RESET", "IDENTITY", identity.getPublicId(),
                "Password reset completed and active sessions revoked.");
    }

    @Override
    @Transactional
    public UserProfileResponse updateProfile(Identity identity, UpdateProfileRequest request) {
        Customer customer = customerRepository.findByIdentityId(identity.getId())
                .orElseThrow(() -> new ResourceNotFoundException("Customer profile not found."));

        if (StringUtils.isNotBlank(request.getFirstName())) {
            customer.setFirstName(request.getFirstName().trim());
        }
        if (request.getMiddleName() != null) {
            customer.setMiddleName(StringUtils.trimToNull(request.getMiddleName()));
        }
        if (StringUtils.isNotBlank(request.getLastName())) {
            customer.setLastName(request.getLastName().trim());
        }
        if (request.getAvatarUrl() != null) {
            customer.setAvatarUrl(StringUtils.trimToNull(request.getAvatarUrl()));
        }
        customerRepository.save(customer);

        auditService.record(identity.getId(), "PROFILE_UPDATED", "CUSTOMER", String.valueOf(customer.getId()),
                "Customer profile updated.");
        return authHelper.buildUserProfile(identity);
    }

    @Override
    @Transactional
    public void changePassword(Identity identity, ChangePasswordRequest request) {
        if (!request.getNewPassword().equals(request.getConfirmPassword())) {
            throw new ValidationException("New password and confirmation password do not match.");
        }
        PasswordCredential credential = passwordCredentialRepository.findByIdentityId(identity.getId())
                .orElseThrow(() -> new ResourceNotFoundException("Password credential not found."));
        if (!passwordEncoder.matches(request.getCurrentPassword(), credential.getPassword())) {
            throw new UnauthorizedException("Current password is incorrect.");
        }
        credential.setPassword(passwordEncoder.encode(request.getNewPassword()));
        credential.setFailedAttempts(0);
        credential.setLockedUntil(null);
        passwordCredentialRepository.save(credential);

        customerNotificationService.publish(identity, "Password Changed",
                "Your Tranzfa sign-in password was updated.", "security");
        auditService.record(identity.getId(), "PASSWORD_CHANGED", "IDENTITY", identity.getPublicId(),
                "Customer updated account password.");
    }

    @Override
    @Transactional
    public InitiatePhoneResponse resendOtp(ResendOtpRequest request) {
        String identifier = request.getIdentifier().trim();
        OtpPurpose purpose = request.getPurpose() != null ? request.getPurpose() : OtpPurpose.REGISTRATION;
        int expiryMins = appProperties.otp() != null && appProperties.otp().expiryMinutes() > 0
                ? appProperties.otp().expiryMinutes()
                : 5;

        if (purpose == OtpPurpose.REGISTRATION) {
            if (!customerRepository.existsByPhone(identifier)) {
                otpService.generateAndSendOtp(identifier, purpose, request.getChannel(), null);
            }
        } else {
            customerRepository.findByIdentifier(identifier).ifPresent(customer ->
                    otpService.generateAndSendOtp(customer.getPhone(), purpose, request.getChannel(), customer.getIdentity()));
        }

        return InitiatePhoneResponse.builder()
                .phone(identifier)
                .message("Verification code resent if eligible.")
                .expiresInSeconds((long) expiryMins * 60)
                .build();
    }
}
