package io.tranzfa.core.auth.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class UpdateProfileRequest {

    @Size(min = 1, max = 100, message = "First name must be at most 100 characters")
    private String firstName;

    @Size(max = 100, message = "Middle name must be at most 100 characters")
    private String middleName;

    @Size(min = 1, max = 100, message = "Last name must be at most 100 characters")
    private String lastName;

    @Size(max = 512, message = "Avatar URL must be at most 512 characters")
    @Pattern(regexp = "^$|^https://.*$", message = "Avatar URL must use HTTPS when supplied")
    @Schema(description = "Optional HTTPS avatar image URL")
    private String avatarUrl;
}
