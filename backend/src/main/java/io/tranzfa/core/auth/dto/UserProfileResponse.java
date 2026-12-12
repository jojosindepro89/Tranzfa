package io.tranzfa.core.auth.dto;

import com.fasterxml.jackson.annotation.JsonProperty;
import io.swagger.v3.oas.annotations.media.Schema;
import io.tranzfa.core.auth.model.enums.IdentityType;
import io.tranzfa.core.auth.model.enums.KycTier;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class UserProfileResponse {

    @Schema(description = "Identity Root Database ID", example = "1")
    private Long identityId;

    @Schema(description = "Identity Public UUID", example = "id_cust_983742")
    private String publicId;

    @Schema(description = "Type of identity", example = "CUSTOMER")
    private IdentityType userType;

    @Schema(description = "Customer Profile ID (if retail customer)", example = "1")
    private Long customerId;

    @Schema(description = "Customer legal first name", example = "Sarah")
    private String firstName;

    @Schema(description = "Customer legal middle name", example = "Chinyere")
    private String middleName;

    @Schema(description = "Customer legal last name", example = "Okonjo")
    private String lastName;

    @Schema(description = "Computed full legal name", example = "Sarah Chinyere Okonjo")
    private String fullName;

    @Schema(description = "Primary email", example = "sarah.okonjo@example.com")
    private String email;

    @Schema(description = "Primary phone", example = "+2348012345678")
    private String phone;

    @Schema(description = "Avatar photo URL", example = "https://images.unsplash.com/photo-1534528741775-53994a69daeb")
    private String avatarUrl;

    @Schema(description = "Date of birth (YYYY-MM-DD)", example = "1998-05-12")
    private String dateOfBirth;

    @Schema(description = "Masked 11-digit BVN stored for CBS onboarding", example = "222*****455")
    private String bvnMasked;

    @Schema(description = "Uploaded Nigerian government ID type (NATIONAL_ID, PASSPORT, DRIVERS_LICENSE, VOTERS_CARD)")
    private String kycDocumentType;

    @Schema(description = "Status of latest uploaded KYC verification record")
    private String kycDocumentStatus;

    @Schema(description = "Primary bank routing code", example = "090999")
    private String primaryBankCode;

    @Schema(description = "Primary Bank Name", example = "Tranzfa Digital Bank")
    private String primaryBankName;

    @Schema(description = "Customer KYC Verification Tier", example = "TIER_1")
    private KycTier kycTier;

    @Schema(description = "Primary NGN account number", example = "2001928374")
    private String primaryAccountNumber;

    @Schema(description = "Current available balance in major currency units (e.g. Naira)", example = "450250.00")
    private BigDecimal primaryAccountBalance;

    @Schema(description = "Current available balance in integer minor units (e.g. Kobo)", example = "45025000")
    private Long primaryAccountBalanceMinor;

    @Schema(description = "Formatted balance with currency symbol for direct UI rendering", example = "₦450,250.00")
    private String primaryAccountBalanceFormatted;

    @Schema(description = "Currency code", example = "NGN")
    private String primaryCurrency;

    @JsonProperty("isPinSet")
    @Schema(description = "Whether the user has set their 4-digit transaction PIN", example = "false")
    private boolean isPinSet;

    @Schema(description = "Currently active/bound device UUID", example = "dev-ios-a918f-2831")
    private String currentDeviceId;

    @JsonProperty("isDeviceCooldownActive")
    @Schema(description = "Whether the configured device switch cooldown is active", example = "false")
    private boolean isDeviceCooldownActive;

    @Schema(description = "Configured daily limit after applying the device switch cooldown", example = "20000.00")
    private BigDecimal effectiveDailyLimit;
}
