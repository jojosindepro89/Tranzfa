package io.tranzfa.core.support.controller;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.common.dto.ApiResponse;
import io.tranzfa.core.common.util.SecurityUtil;
import io.tranzfa.core.support.dto.SupportTicketRequest;
import io.tranzfa.core.support.service.SupportService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/v1/support")
@RequiredArgsConstructor
@SecurityRequirement(name = "BearerAuth")
@Tag(name = "Support Center", description = "Support desk tickets, email relay, in-app voice session signaling, and callbacks")
public class SupportController {

    private final SupportService supportService;
    private final SecurityUtil securityUtil;

    @PostMapping("/tickets")
    @Operation(summary = "Submit a support enquiry ticket")
    public ResponseEntity<ApiResponse<Map<String, Object>>> createTicket(
            @Valid @RequestBody SupportTicketRequest request) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        return ResponseEntity.ok(ApiResponse.success("Support ticket logged",
                supportService.submitSupportTicket(customer, request)));
    }

    @GetMapping("/tickets")
    @Operation(summary = "List submitted support tickets")
    public ResponseEntity<ApiResponse<List<Map<String, Object>>>> listTickets() {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        return ResponseEntity.ok(ApiResponse.success("Support tickets retrieved",
                supportService.listSupportTickets(customer.getId())));
    }

    @PostMapping("/calls/start")
    @Operation(summary = "Start an in-app support voice call session")
    public ResponseEntity<ApiResponse<Map<String, Object>>> startCall(
            @RequestBody(required = false) Map<String, String> payload) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        String queue = payload != null ? payload.get("queueName") : null;
        String channel = payload != null ? payload.get("channel") : null;
        return ResponseEntity.ok(ApiResponse.success("Support call started",
                supportService.startCallSession(customer, queue, channel)));
    }

    @PatchMapping("/calls/{callReference}/end")
    @Operation(summary = "End an in-app support voice call session and record duration")
    public ResponseEntity<ApiResponse<Map<String, Object>>> endCall(
            @PathVariable String callReference,
            @RequestBody(required = false) Map<String, Object> payload) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        int duration = 0;
        String notes = null;
        if (payload != null) {
            Object rawDur = payload.get("durationSeconds");
            if (rawDur instanceof Number n) {
                duration = n.intValue();
            }
            Object rawNotes = payload.get("notes");
            if (rawNotes != null) {
                notes = rawNotes.toString();
            }
        }
        return ResponseEntity.ok(ApiResponse.success("Support call ended",
                supportService.endCallSession(customer, callReference, duration, notes)));
    }

    @PostMapping("/calls/callback")
    @Operation(summary = "Request an agent callback to the customer's phone")
    public ResponseEntity<ApiResponse<Map<String, Object>>> requestCallback(
            @RequestBody(required = false) Map<String, String> payload) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        String phone = payload != null ? payload.get("callbackPhone") : null;
        String reason = payload != null ? payload.get("reason") : null;
        return ResponseEntity.ok(ApiResponse.success("Callback scheduled",
                supportService.requestCallback(customer, phone, reason)));
    }
}
