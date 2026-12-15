package io.tranzfa.core.support.dto;

import jakarta.validation.constraints.NotBlank;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class SupportTicketRequest {

    private String category;

    @NotBlank(message = "Support email subject is required")
    private String subject;

    @NotBlank(message = "Support message body is required")
    private String messageBody;

    private String recipientEmail;
}
