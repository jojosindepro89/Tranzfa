package io.tranzfa.core.auth.service;

import io.tranzfa.core.account.model.entity.Account;
import io.tranzfa.core.account.model.enums.AccountStatus;
import io.tranzfa.core.account.model.enums.AccountType;
import io.tranzfa.core.account.service.AccountService;
import io.tranzfa.core.audit.service.AuditService;
import io.tranzfa.core.auth.dto.AuthTokenResponse;
import io.tranzfa.core.auth.dto.ChangePasswordRequest;
import io.tranzfa.core.auth.dto.ForgotPasswordRequest;
import io.tranzfa.core.auth.dto.InitiatePhoneRequest;
import io.tranzfa.core.auth.dto.InitiatePhoneResponse;
import io.tranzfa.core.auth.dto.PersonalDetailsRequest;
import io.tranzfa.core.auth.dto.ResetPasswordRequest;
import io.tranzfa.core.auth.dto.UpdateProfileRequest;
import io.tranzfa.core.auth.dto.UploadDocumentRequest;
import io.tranzfa.core.auth.dto.UserProfileResponse;
import io.tranzfa.core.auth.dto.VerifyOtpRequest;
import io.tranzfa.core.auth.dto.VerifyOtpResponse;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.model.entity.Identity;
import io.tranzfa.core.auth.model.entity.PasswordCredential;
import io.tranzfa.core.auth.model.enums.IdentityType;
import io.tranzfa.core.auth.model.enums.KycTier;
import io.tranzfa.core.auth.model.enums.OtpPurpose;
import io.tranzfa.core.auth.repository.CustomerRepository;
import io.tranzfa.core.auth.repository.IdentityRepository;
import io.tranzfa.core.auth.repository.PasswordCredentialRepository;
import io.tranzfa.core.auth.repository.SessionRepository;
import io.tranzfa.core.auth.strategy.LoginStrategyFactory;
import io.tranzfa.core.banking.provider.exception.IdentityVerificationFailedException;
import io.tranzfa.core.common.exception.ConflictException;
import io.tranzfa.core.config.AppProperties;
import io.tranzfa.core.config.CbsProperties;
import io.tranzfa.core.config.OrebanProperties;
import io.tranzfa.core.kyc.model.entity.KycVerification;
import io.tranzfa.core.kyc.repository.KycVerificationRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class AuthServiceTest {

    @Mock
    private IdentityRepository identityRepository;
    @Mock
    private CustomerRepository customerRepository;
    @Mock
    private PasswordCredentialRepository passwordCredentialRepository;
    @Mock
    private AccountService accountService;
    @Mock
    private KycVerificationRepository kycVerificationRepository;
    @Mock
    private SessionRepository sessionRepository;
    @Mock
    private OtpService otpService;
    @Mock
    private PinService pinService;
    @Mock
    private JwtTokenProvider jwtTokenProvider;
    @Mock
    private AuthHelper authHelper;
    @Mock
    private LoginStrategyFactory loginStrategyFactory;
    @Mock
    private CustomerNotificationService customerNotificationService;
    @Mock
    private AuditService auditService;

    private PasswordEncoder passwordEncoder;
    private AuthService authService;

    @BeforeEach
    void setUp() {
        passwordEncoder = new BCryptPasswordEncoder();
        AppProperties.Otp otpProps = new AppProperties.Otp(10, true);
        AppProperties appProperties = new AppProperties(null, null, otpProps, null, null, null, null);
        CbsProperties cbsProps = new CbsProperties("mock", true, true, true, true);
        OrebanProperties orebanProps = new OrebanProperties(
                "", "", "", "", "", "090999", "Tranzfa Digital Bank",
                "/a", "/b", "/c", "/d", "/e", "/f", 10, 25);

        authService = new io.tranzfa.core.auth.service.impl.AuthServiceImpl(
                identityRepository,
                customerRepository,
                passwordCredentialRepository,
                accountService,
                kycVerificationRepository,
                sessionRepository,
                otpService,
                pinService,
                jwtTokenProvider,
                authHelper,
                loginStrategyFactory,
                passwordEncoder,
                appProperties,
                cbsProps,
                orebanProps,
                customerNotificationService,
                auditService
        );
    }

    @Test
    @DisplayName("Should successfully initiate phone onboarding and dispatch OTP")
    void shouldInitiatePhoneOnboarding() {
        InitiatePhoneRequest request = InitiatePhoneRequest.builder()
                .phone("+2348012345678")
                .build();

        when(customerRepository.existsByPhone("+2348012345678")).thenReturn(false);

        InitiatePhoneResponse response = authService.initiatePhone(request);

        assertThat(response.getPhone()).isEqualTo("+2348012345678");
        assertThat(response.getExpiresInSeconds()).isEqualTo(600);
        verify(otpService).generateAndSendOtp(eq("+2348012345678"), eq(OtpPurpose.REGISTRATION), any(), any());
    }

    @Test
    @DisplayName("Should reject phone onboarding if phone number already registered")
    void shouldRejectDuplicatePhone() {
        InitiatePhoneRequest request = InitiatePhoneRequest.builder()
                .phone("+2348012345678")
                .build();

        when(customerRepository.existsByPhone("+2348012345678")).thenReturn(true);

        assertThatThrownBy(() -> authService.initiatePhone(request))
                .isInstanceOf(ConflictException.class)
                .hasMessageContaining("already registered");
    }

    @Test
    @DisplayName("Should register personal details, delegate account provisioning, and return tokens")
    void shouldRegisterPersonalDetailsSuccessfully() {
        PersonalDetailsRequest request = PersonalDetailsRequest.builder()
                .phone("+2348012345678")
                .firstName("Sarah")
                .middleName("Chinyere")
                .lastName("Okonjo")
                .email("sarah.okonjo@example.com")
                .password("Password123!")
                .dateOfBirth("1998-05-12")
                .bvnOrNin("22233344455")
                .build();

        when(customerRepository.existsByPhone("+2348012345678")).thenReturn(false);
        when(customerRepository.existsByEmail("sarah.okonjo@example.com")).thenReturn(false);

        Identity savedIdentity = Identity.builder()
                .publicId("id_cust_1")
                .identityType(IdentityType.CUSTOMER)
                .status("ACTIVE")
                .build();
        savedIdentity.setId(1L);
        when(identityRepository.save(any(Identity.class))).thenReturn(savedIdentity);

        Customer savedCustomer = Customer.builder()
                .identity(savedIdentity)
                .firstName("Sarah")
                .middleName("Chinyere")
                .lastName("Okonjo")
                .email("sarah.okonjo@example.com")
                .phone("+2348012345678")
                .kycTier(KycTier.TIER_2)
                .build();
        savedCustomer.setId(10L);
        when(customerRepository.save(any(Customer.class))).thenReturn(savedCustomer);

        Account savedAccount = Account.builder()
                .customer(savedCustomer)
                .accountNumber("2001928374")
                .accountName("Sarah Chinyere Okonjo")
                .currency("NGN")
                .accountType(AccountType.SAVINGS)
                .status(AccountStatus.ACTIVE)
                .availableBalance(0L)
                .ledgerBalance(0L)
                .dailyLimit(20_000_000L)
                .build();
        savedAccount.setId(50L);
        when(accountService.createAccount(eq(savedCustomer), eq("1998-05-12"), eq("22233344455")))
                .thenReturn(savedAccount);

        AuthTokenResponse mockResponse = AuthTokenResponse.builder()
                .accessToken("access-token-abc")
                .refreshToken("refresh-token-xyz")
                .user(UserProfileResponse.builder()
                        .fullName("Sarah Chinyere Okonjo")
                        .email("sarah.okonjo@example.com")
                        .primaryAccountNumber("2001928374")
                        .primaryBankCode("090999")
                        .primaryBankName("Tranzfa Digital Bank")
                        .isPinSet(false)
                        .build())
                .build();
        when(authHelper.issueTokensAndCreateSession(eq(savedIdentity), any(), any(), any(), any()))
                .thenReturn(mockResponse);

        AuthTokenResponse response = authService.registerPersonalDetails(request);

        assertThat(response.getAccessToken()).isEqualTo("access-token-abc");
        assertThat(response.getUser().getFullName()).isEqualTo("Sarah Chinyere Okonjo");
        assertThat(response.getUser().isPinSet()).isFalse();

        verify(passwordCredentialRepository).save(any(PasswordCredential.class));
        verify(accountService).createAccount(eq(savedCustomer), eq("1998-05-12"), eq("22233344455"));
    }

    @Test
    @DisplayName("Should halt onboarding immediately when banking rail provider rejects identity verification")
    void shouldHaltOnboardingWhenIdentityVerificationFails() {
        PersonalDetailsRequest request = PersonalDetailsRequest.builder()
                .phone("+2348012345678")
                .firstName("Sarah")
                .lastName("Okonjo")
                .email("sarah.okonjo@example.com")
                .password("Password123!")
                .dateOfBirth("1998-05-12")
                .bvnOrNin("00000000000")
                .build();

        when(customerRepository.existsByPhone("+2348012345678")).thenReturn(false);
        when(customerRepository.existsByEmail("sarah.okonjo@example.com")).thenReturn(false);

        Identity savedIdentity = Identity.builder()
                .publicId("id_cust_1")
                .identityType(IdentityType.CUSTOMER)
                .status("ACTIVE")
                .build();
        savedIdentity.setId(1L);
        when(identityRepository.save(any(Identity.class))).thenReturn(savedIdentity);

        Customer savedCustomer = Customer.builder()
                .identity(savedIdentity)
                .firstName("Sarah")
                .lastName("Okonjo")
                .email("sarah.okonjo@example.com")
                .phone("+2348012345678")
                .kycTier(KycTier.TIER_2)
                .build();
        savedCustomer.setId(10L);
        when(customerRepository.save(any(Customer.class))).thenReturn(savedCustomer);

        when(accountService.createAccount(eq(savedCustomer), eq("1998-05-12"), eq("00000000000")))
                .thenThrow(new IdentityVerificationFailedException("Identity verification failed: BVN details do not match provider records."));

        assertThatThrownBy(() -> authService.registerPersonalDetails(request))
                .isInstanceOf(IdentityVerificationFailedException.class)
                .hasMessageContaining("BVN details do not match");

        // Verify tokens are never issued
        verify(authHelper, never()).issueTokensAndCreateSession(any(), any(), any(), any(), any());
    }

    @Test
    @DisplayName("Should verify OTP via unified endpoint for REGISTRATION purpose")
    void shouldVerifyOtpUnifiedForRegistration() {
        VerifyOtpRequest request = VerifyOtpRequest.builder()
                .identifier("+2348012345678")
                .otpCode("654321")
                .purpose(OtpPurpose.REGISTRATION)
                .build();

        when(otpService.verifyOtp("+2348012345678", "654321", OtpPurpose.REGISTRATION)).thenReturn(true);
        when(jwtTokenProvider.generateVerificationToken("+2348012345678")).thenReturn("mock-reg-token");

        VerifyOtpResponse response = authService.verifyOtp(request);

        assertThat(response.isVerified()).isTrue();
        assertThat(response.getPurpose()).isEqualTo(OtpPurpose.REGISTRATION);
        assertThat(response.getVerificationToken()).isEqualTo("mock-reg-token");
    }

    @Test
    @DisplayName("Should verify OTP via unified endpoint for LOGIN_2FA and return session tokens")
    void shouldVerifyOtpUnifiedForLogin2FA() {
        VerifyOtpRequest request = VerifyOtpRequest.builder()
                .identifier("+2348012345678")
                .otpCode("987654")
                .purpose(OtpPurpose.LOGIN_2FA)
                .deviceId("dev-iphone-15")
                .deviceName("iPhone 15 Pro")
                .build();

        Identity sampleIdentity = Identity.builder()
                .publicId("id_cust_123")
                .identityType(IdentityType.CUSTOMER)
                .build();

        AuthTokenResponse mockTokens = AuthTokenResponse.builder()
                .accessToken("mock-access-token")
                .refreshToken("mock-refresh-token")
                .build();

        when(otpService.verifyOtp("+2348012345678", "987654", OtpPurpose.LOGIN_2FA)).thenReturn(true);
        when(authHelper.resolveIdentity("+2348012345678", IdentityType.CUSTOMER)).thenReturn(sampleIdentity);
        when(authHelper.issueTokensAndCreateSession(sampleIdentity, "dev-iphone-15", "iPhone 15 Pro", null, null))
                .thenReturn(mockTokens);

        VerifyOtpResponse response = authService.verifyOtp(request);

        assertThat(response.isVerified()).isTrue();
        assertThat(response.getPurpose()).isEqualTo(OtpPurpose.LOGIN_2FA);
        assertThat(response.getAuthTokens()).isNotNull();
        assertThat(response.getAuthTokens().getAccessToken()).isEqualTo("mock-access-token");
    }

    @Test
    @DisplayName("Should record uploaded document as PENDING_REVIEW without elevating tier prematurely")
    void shouldUploadDocumentAndSetPendingReviewWithoutPrematureTierElevation() {
        Identity identity = Identity.builder().publicId("id_cust_10").identityType(IdentityType.CUSTOMER).build();
        identity.setId(10L);

        Customer customer = Customer.builder()
                .identity(identity)
                .firstName("Sarah")
                .lastName("Okonjo")
                .kycTier(KycTier.TIER_2)
                .build();
        customer.setId(10L);

        UploadDocumentRequest request = UploadDocumentRequest.builder()
                .documentType("PASSPORT")
                .documentUrl("https://storage.tranzfa.io/kyc/passport_10.jpg")
                .build();

        when(customerRepository.findByIdentityId(10L)).thenReturn(java.util.Optional.of(customer));
        when(authHelper.buildUserProfile(identity)).thenReturn(UserProfileResponse.builder()
                .customerId(10L)
                .kycTier(KycTier.TIER_2)
                .build());

        UserProfileResponse response = authService.uploadDocument(identity, request);

        // Verify tier remains TIER_2 (NOT TIER_3)
        assertThat(response.getKycTier()).isEqualTo(KycTier.TIER_2);

        // Verify KycVerification was saved with status PENDING_REVIEW
        org.mockito.ArgumentCaptor<KycVerification> captor = org.mockito.ArgumentCaptor.forClass(KycVerification.class);
        verify(kycVerificationRepository).save(captor.capture());
        KycVerification savedKyc = captor.getValue();
        assertThat(savedKyc.getStatus()).isEqualTo("PENDING_REVIEW");
        assertThat(savedKyc.getDocumentType()).isEqualTo("PASSPORT");

        // Verify accountService.updateDailyLimits was NEVER called prematurely
        verify(accountService, never()).updateDailyLimits(any(), any());
    }

    @Test
    @DisplayName("Should initiate password reset without enumerating unknown identifiers")
    void shouldInitiatePasswordResetSafely() {
        when(customerRepository.findByIdentifier("+2348099999999")).thenReturn(java.util.Optional.empty());
        InitiatePhoneResponse unknownRes = authService.initiatePasswordReset(
                ForgotPasswordRequest.builder().identifier("+2348099999999").build());
        assertThat(unknownRes.getMessage()).contains("If an active account matches");
        verify(otpService, never()).generateAndSendOtp(eq("+2348099999999"), any(), any(), any());

        Identity id = Identity.builder().publicId("id_cust_99").identityType(IdentityType.CUSTOMER).build();
        id.setId(99L);
        Customer cust = Customer.builder().identity(id).phone("+2348012345678").email("ada@tranzfa.io").build();
        when(customerRepository.findByIdentifier("ada@tranzfa.io")).thenReturn(java.util.Optional.of(cust));

        InitiatePhoneResponse knownRes = authService.initiatePasswordReset(
                ForgotPasswordRequest.builder().identifier("ada@tranzfa.io").build());
        assertThat(knownRes.getMessage()).contains("If an active account matches");
        verify(otpService).generateAndSendOtp(eq("+2348012345678"), eq(OtpPurpose.PASSWORD_RESET), any(), eq(id));
    }

    @Test
    @DisplayName("Should reset password after verification token check and revoke active sessions")
    void shouldResetPasswordAndRevokeSessions() {
        Identity id = Identity.builder().publicId("id_cust_99").identityType(IdentityType.CUSTOMER).build();
        id.setId(99L);
        Customer cust = Customer.builder().identity(id).phone("+2348012345678").email("ada@tranzfa.io").build();
        PasswordCredential cred = PasswordCredential.builder().identity(id).password("old-hash").failedAttempts(2).build();
        io.tranzfa.core.auth.model.entity.Session activeSession = io.tranzfa.core.auth.model.entity.Session.builder()
                .identity(id).refreshToken("hash").build();

        when(customerRepository.findByIdentifier("ada@tranzfa.io")).thenReturn(java.util.Optional.of(cust));
        when(passwordCredentialRepository.findByIdentityId(99L)).thenReturn(java.util.Optional.of(cred));
        when(sessionRepository.findAllByIdentityIdAndRevokedAtIsNull(99L)).thenReturn(java.util.List.of(activeSession));

        authService.resetPassword(ResetPasswordRequest.builder()
                .identifier("ada@tranzfa.io")
                .verificationToken("verified-jwt")
                .newPassword("NewStrongPass123!")
                .confirmPassword("NewStrongPass123!")
                .build());

        verify(jwtTokenProvider).validateVerificationToken("verified-jwt", "+2348012345678");
        assertThat(passwordEncoder.matches("NewStrongPass123!", cred.getPassword())).isTrue();
        assertThat(cred.getFailedAttempts()).isZero();
        assertThat(activeSession.getRevokedAt()).isNotNull();
        verify(auditService).record(eq(99L), eq("PASSWORD_RESET"), eq("IDENTITY"), eq("id_cust_99"), any());
    }

    @Test
    @DisplayName("Should allow registration and login without CBS when accountOpeningOnRegistration is false")
    void shouldRegisterWithoutCbsAccountWhenDeferred() {
        CbsProperties deferredCbs = new CbsProperties("oreban", true, true, false, true);
        OrebanProperties emptyOreban = new OrebanProperties(
                "", "", "", "", "", "090999", "Tranzfa Digital Bank",
                "/a", "/b", "/c", "/d", "/e", "/f", 10, 25);
        AppProperties appProps = new AppProperties(null, null, new AppProperties.Otp(10, true), null, null, null, null);

        AuthService deferredService = new io.tranzfa.core.auth.service.impl.AuthServiceImpl(
                identityRepository, customerRepository, passwordCredentialRepository,
                accountService, kycVerificationRepository, sessionRepository,
                otpService, pinService, jwtTokenProvider, authHelper,
                loginStrategyFactory, passwordEncoder, appProps, deferredCbs, emptyOreban,
                customerNotificationService, auditService);

        PersonalDetailsRequest req = PersonalDetailsRequest.builder()
                .phone("+2348012345678")
                .firstName("Chidi")
                .lastName("Okonkwo")
                .email("chidi@tranzfa.io")
                .password("Password123!")
                .dateOfBirth("1997-04-19")
                .bvnOrNin("22233344455")
                .documentType("DRIVERS_LICENSE")
                .documentNumber("ABC123456DE")
                .documentUrl("data:image/jpeg;base64,/9j/test")
                .build();

        when(customerRepository.existsByPhone("+2348012345678")).thenReturn(false);
        when(customerRepository.existsByEmail("chidi@tranzfa.io")).thenReturn(false);

        Identity id = Identity.builder().publicId("id_def_1").identityType(IdentityType.CUSTOMER).status("ACTIVE").build();
        id.setId(55L);
        when(identityRepository.save(any(Identity.class))).thenReturn(id);
        when(customerRepository.save(any(Customer.class))).thenAnswer(inv -> inv.getArgument(0));
        when(authHelper.issueTokensAndCreateSession(eq(id), any(), any(), any(), any()))
                .thenReturn(AuthTokenResponse.builder()
                        .accessToken("jwt-deferred")
                        .user(UserProfileResponse.builder().fullName("Chidi Okonkwo").primaryAccountNumber(null).build())
                        .build());

        AuthTokenResponse res = deferredService.registerPersonalDetails(req);

        assertThat(res.getAccessToken()).isEqualTo("jwt-deferred");
        assertThat(res.getUser().getPrimaryAccountNumber()).isNull();
        verify(accountService, never()).createAccount(any(), any(), any());

        org.mockito.ArgumentCaptor<KycVerification> kycCaptor = org.mockito.ArgumentCaptor.forClass(KycVerification.class);
        verify(kycVerificationRepository).save(kycCaptor.capture());
        assertThat(kycCaptor.getValue().getBvnMasked()).isEqualTo("222*****455");
        assertThat(kycCaptor.getValue().getDateOfBirth()).isEqualTo("1997-04-19");
        assertThat(kycCaptor.getValue().getDocumentType()).isEqualTo("DRIVERS_LICENSE");
        assertThat(kycCaptor.getValue().getDocumentNumber()).isEqualTo("ABC123456DE");
        assertThat(kycCaptor.getValue().getStatus()).isEqualTo("PENDING_REVIEW");

        PersonalDetailsRequest missingBvn = PersonalDetailsRequest.builder()
                .phone("+2348012345679")
                .firstName("Chidi")
                .lastName("Okonkwo")
                .email("chidi2@tranzfa.io")
                .password("Password123!")
                .build();
        assertThatThrownBy(() -> deferredService.registerPersonalDetails(missingBvn))
                .isInstanceOf(io.tranzfa.core.common.exception.ValidationException.class)
                .hasMessageContaining("11-digit Bank Verification Number");
    }

    @Test
    @DisplayName("Should update customer profile and change password with current password check")
    void shouldUpdateProfileAndChangePassword() {
        Identity id = Identity.builder().publicId("id_cust_5").identityType(IdentityType.CUSTOMER).build();
        id.setId(5L);
        Customer cust = Customer.builder().identity(id).firstName("Old").lastName("Name").email("a@b.io").phone("+234801").build();
        cust.setId(50L);

        when(customerRepository.findByIdentityId(5L)).thenReturn(java.util.Optional.of(cust));
        when(authHelper.buildUserProfile(id)).thenReturn(UserProfileResponse.builder().fullName("Ada Okafor").build());

        UserProfileResponse updated = authService.updateProfile(id, UpdateProfileRequest.builder()
                .firstName("Ada")
                .lastName("Okafor")
                .build());
        assertThat(cust.getFirstName()).isEqualTo("Ada");
        assertThat(updated.getFullName()).isEqualTo("Ada Okafor");

        PasswordCredential cred = PasswordCredential.builder()
                .identity(id)
                .password(passwordEncoder.encode("CurrentPass1!"))
                .build();
        when(passwordCredentialRepository.findByIdentityId(5L)).thenReturn(java.util.Optional.of(cred));

        authService.changePassword(id, ChangePasswordRequest.builder()
                .currentPassword("CurrentPass1!")
                .newPassword("NewPass99!")
                .confirmPassword("NewPass99!")
                .build());
        assertThat(passwordEncoder.matches("NewPass99!", cred.getPassword())).isTrue();
    }
}
