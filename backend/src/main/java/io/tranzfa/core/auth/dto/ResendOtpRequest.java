package io.tranzfa.core.auth.dto;

import io.tranzfa.core.auth.model.enums.OtpChannel;
import io.tranzfa.core.auth.model.enums.OtpPurpose;
import jakarta.validation.constraints.NotBlank;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class ResendOtpRequest {

    @NotBlank(message = "Recipient phone or email identifier is required")
    private String identifier;

    @Builder.Default
    private OtpPurpose purpose = OtpPurpose.REGISTRATION;

    @Builder.Default
    private OtpChannel channel = OtpChannel.SMS;
}
