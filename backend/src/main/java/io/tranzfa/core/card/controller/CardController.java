package io.tranzfa.core.card.controller;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.card.dto.IssueCardRequest;
import io.tranzfa.core.card.dto.PaymentCardResponse;
import io.tranzfa.core.card.service.CardService;
import io.tranzfa.core.common.dto.ApiResponse;
import io.tranzfa.core.common.util.SecurityUtil;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/v1/cards")
@RequiredArgsConstructor
@SecurityRequirement(name = "BearerAuth")
@Tag(name = "Cards", description = "Virtual and physical debit card issuing and freeze controls")
public class CardController {

    private final CardService cardService;
    private final SecurityUtil securityUtil;

    @PostMapping("/issue")
    @Operation(summary = "Issue a new virtual or physical card bound to customer primary account")
    public ResponseEntity<ApiResponse<PaymentCardResponse>> issueCard(@Valid @RequestBody IssueCardRequest request) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        PaymentCardResponse response = cardService.issueCard(customer, request);
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.success("Payment card issued successfully", response));
    }

    @GetMapping
    @Operation(summary = "List issued payment cards for current customer")
    public ResponseEntity<ApiResponse<List<PaymentCardResponse>>> listCards() {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        return ResponseEntity.ok(ApiResponse.success("Payment cards retrieved", cardService.listCards(customer.getId())));
    }

    @PatchMapping("/{cardId}/freeze")
    @Operation(summary = "Freeze an active payment card")
    public ResponseEntity<ApiResponse<PaymentCardResponse>> freezeCard(@PathVariable Long cardId) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        return ResponseEntity.ok(ApiResponse.success("Card frozen", cardService.updateStatus(customer, cardId, "FROZEN")));
    }

    @PatchMapping("/{cardId}/unfreeze")
    @Operation(summary = "Unfreeze a payment card")
    public ResponseEntity<ApiResponse<PaymentCardResponse>> unfreezeCard(@PathVariable Long cardId) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        return ResponseEntity.ok(ApiResponse.success("Card unfrozen", cardService.updateStatus(customer, cardId, "ACTIVE")));
    }
}
