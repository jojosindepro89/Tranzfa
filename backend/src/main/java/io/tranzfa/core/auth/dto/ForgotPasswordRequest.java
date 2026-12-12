package io.tranzfa.core.auth.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import io.tranzfa.core.auth.model.enums.OtpChannel;
import jakarta.validation.constraints.NotBlank;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class ForgotPasswordRequest {

    @NotBlank(message = "Phone number or email identifier is required")
    @Schema(description = "Customer phone number or email address", example = "+2348012345678")
    private String identifier;

    @Builder.Default
    @Schema(description = "Preferred OTP delivery channel", example = "SMS")
    private OtpChannel channel = OtpChannel.SMS;
}
