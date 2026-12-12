package io.tranzfa.core.auth.service;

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
import io.tranzfa.core.auth.model.entity.Identity;

public interface AuthService {

    InitiatePhoneResponse initiatePhone(InitiatePhoneRequest request);

    VerifyOtpResponse verifyOtp(VerifyOtpRequest request);

    AuthTokenResponse registerPersonalDetails(PersonalDetailsRequest request);

    UserProfileResponse uploadDocument(Identity identity, UploadDocumentRequest request);

    AuthTokenResponse login(LoginRequest request);

    AuthTokenResponse refreshToken(RefreshTokenRequest request);

    void logout(Identity identity, String refreshToken);

    UserProfileResponse getCurrentUserProfile(Identity identity);

    InitiatePhoneResponse initiatePasswordReset(ForgotPasswordRequest request);

    void resetPassword(ResetPasswordRequest request);

    UserProfileResponse updateProfile(Identity identity, UpdateProfileRequest request);

    void changePassword(Identity identity, ChangePasswordRequest request);

    InitiatePhoneResponse resendOtp(ResendOtpRequest request);
}
