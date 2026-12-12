package io.tranzfa.core.transfer.dto;

import com.fasterxml.jackson.annotation.JsonAlias;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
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
public class TransferRequest {

    @NotBlank(message = "Idempotency key is required")
    @Size(max = 128)
    private String idempotencyKey;

    @NotBlank(message = "Destination bank code is required")
    @JsonAlias({"bankCode", "destination_bank_code"})
    private String destinationBankCode;

    @NotBlank(message = "Destination account number is required")
    @Pattern(regexp = "^\\d{10}$", message = "Destination account number must be a 10-digit NUBAN")
    @JsonAlias({"accountNumber", "destination_account_number"})
    private String destinationAccountNumber;

    @JsonAlias({"recipientName", "destination_account_name"})
    private String destinationAccountName;

    @JsonAlias({"bankName", "destination_bank_name"})
    private String destinationBankName;

    @Min(value = 100, message = "Minimum transfer amount is ₦1.00 (100 kobo)")
    @JsonAlias("amount_minor")
    private long amountMinor;

    @Size(max = 255)
    private String narration;

    private String pin;
}
