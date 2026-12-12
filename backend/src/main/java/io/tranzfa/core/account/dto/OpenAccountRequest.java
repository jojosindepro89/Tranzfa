package io.tranzfa.core.account.dto;

import jakarta.validation.constraints.Pattern;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class OpenAccountRequest {

    @Pattern(regexp = "^$|^\\d{4}-\\d{2}-\\d{2}$", message = "Date of birth must follow YYYY-MM-DD format")
    private String dateOfBirth;

    @Pattern(regexp = "^$|^\\d{11}$", message = "BVN/NIN must be 11 digits")
    private String bvnOrNin;
}
