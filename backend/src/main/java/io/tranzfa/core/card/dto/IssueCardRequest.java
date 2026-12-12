package io.tranzfa.core.card.dto;

import com.fasterxml.jackson.annotation.JsonAlias;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class IssueCardRequest {

    @NotBlank(message = "Card brand is required (VISA, MASTERCARD, VERVE)")
    @JsonAlias("card_brand")
    private String cardBrand;

    @NotBlank(message = "Card type is required (VIRTUAL, PHYSICAL)")
    @JsonAlias("card_type")
    private String cardType;

    @NotBlank(message = "Cardholder name is required")
    @JsonAlias("cardholder_name")
    private String cardholderName;

    @Min(value = 100000, message = "Minimum daily card limit is ₦1,000.00")
    @JsonAlias({"daily_limit_cents", "daily_limit_minor"})
    @Builder.Default
    private long dailyLimitMinor = 5_000_000L;
}
