package io.tranzfa.core.support.service;

import io.tranzfa.core.audit.service.AuditService;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.service.CustomerNotificationService;
import io.tranzfa.core.common.exception.ResourceNotFoundException;
import io.tranzfa.core.common.exception.ValidationException;
import io.tranzfa.core.common.util.CodeGenerationUtil;
import io.tranzfa.core.config.SupportProperties;
import io.tranzfa.core.support.dto.DisputeCreateRequest;
import io.tranzfa.core.support.dto.SupportTicketRequest;
import io.tranzfa.core.support.model.entity.DisputeTicket;
import io.tranzfa.core.support.model.entity.SupportCallSession;
import io.tranzfa.core.support.model.entity.SupportTicket;
import io.tranzfa.core.support.repository.DisputeTicketRepository;
import io.tranzfa.core.support.repository.SupportCallSessionRepository;
import io.tranzfa.core.support.repository.SupportTicketRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.apache.commons.lang3.StringUtils;
import org.springframework.http.MediaType;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.client.RestClient;

import java.math.BigDecimal;
import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Slf4j
@Service
@RequiredArgsConstructor
public class SupportService {

    private final DisputeTicketRepository disputeTicketRepository;
    private final SupportTicketRepository supportTicketRepository;
    private final SupportCallSessionRepository supportCallSessionRepository;
    private final CustomerNotificationService customerNotificationService;
    private final AuditService auditService;
    private final SupportProperties supportProperties;

    @Transactional
    public Map<String, Object> createDispute(Customer customer, DisputeCreateRequest request) {
        String ticketNum = "DSP-" + CodeGenerationUtil.generateNumericString(8);
        long amountMinor = BigDecimal.valueOf(request.getAmount()).movePointRight(2).longValue();
        String currency = StringUtils.defaultIfBlank(request.getCurrency(), "NGN").trim().toUpperCase();

        DisputeTicket saved = disputeTicketRepository.save(DisputeTicket.builder()
                .ticketNumber(ticketNum)
                .customer(customer)
                .transactionReference(request.getReference().trim())
                .category(request.getCategory().trim())
                .description(StringUtils.left(StringUtils.defaultString(request.getDescription()).trim(), 1000))
                .disputedAmount(amountMinor)
                .currency(currency)
                .status("OPEN")
                .build());

        customerNotificationService.publish(customer.getIdentity(),
                "Dispute Logged (" + ticketNum + ")",
                "Your dispute for " + saved.getTransactionReference() + " is under review.",
                "security");
        auditService.record(customer.getIdentity().getId(), "DISPUTE_LOGGED",
                "DISPUTE_TICKET", ticketNum, saved.getCategory());

        return toDisputeMap(saved);
    }

    @Transactional(readOnly = true)
    public List<Map<String, Object>> listDisputes(Long customerId) {
        return disputeTicketRepository.findAllByCustomerIdOrderByCreatedOnDesc(customerId).stream()
                .map(this::toDisputeMap)
                .toList();
    }

    @Transactional
    public Map<String, Object> submitSupportTicket(Customer customer, SupportTicketRequest request) {
        String ticketNum = "SUP-" + CodeGenerationUtil.generateNumericString(8);
        String recipient = StringUtils.defaultIfBlank(request.getRecipientEmail(), supportProperties.email()).trim();
        String category = StringUtils.defaultIfBlank(request.getCategory(), "Account & App Support").trim();

        boolean webhookConfigured = StringUtils.isNotBlank(supportProperties.webhookUrl());
        String deliveryStatus = "QUEUED_IN_DESK";
        if (webhookConfigured) {
            deliveryStatus = relayToSupportDeskWebhook(ticketNum, customer, category, request, recipient)
                    ? "DISPATCHED"
                    : "QUEUED_IN_DESK";
        }

        SupportTicket saved = supportTicketRepository.save(SupportTicket.builder()
                .ticketNumber(ticketNum)
                .customer(customer)
                .category(category)
                .subject(StringUtils.left(request.getSubject().trim(), 255))
                .messageBody(StringUtils.left(request.getMessageBody().trim(), 4000))
                .recipientEmail(recipient)
                .deliveryChannel(webhookConfigured ? "WEBHOOK_DESK" : "SUPPORT_DESK")
                .deliveryStatus(deliveryStatus)
                .status("OPEN")
                .build());

        customerNotificationService.publish(customer.getIdentity(),
                "Support Ticket " + ticketNum,
                "Your support enquiry has been logged with Tranzfa Support Desk.",
                "account");
        auditService.record(customer.getIdentity().getId(), "SUPPORT_TICKET_CREATED",
                "SUPPORT_TICKET", ticketNum, category);

        return toSupportTicketMap(saved);
    }

    @Transactional(readOnly = true)
    public List<Map<String, Object>> listSupportTickets(Long customerId) {
        return supportTicketRepository.findAllByCustomerIdOrderByCreatedOnDesc(customerId).stream()
                .map(this::toSupportTicketMap)
                .toList();
    }

    @Transactional
    public Map<String, Object> startCallSession(Customer customer, String queueName, String channel) {
        String callRef = "CALL-" + CodeGenerationUtil.generateNumericString(8);
        SupportCallSession session = supportCallSessionRepository.save(SupportCallSession.builder()
                .callReference(callRef)
                .customer(customer)
                .channel(StringUtils.defaultIfBlank(channel, "IN_APP_VOICE").trim().toUpperCase())
                .queueName(StringUtils.defaultIfBlank(queueName, "GENERAL_SUPPORT").trim().toUpperCase())
                .status("CONNECTED")
                .durationSeconds(0)
                .build());

        auditService.record(customer.getIdentity().getId(), "SUPPORT_CALL_STARTED",
                "SUPPORT_CALL", callRef, session.getChannel());

        return toCallSessionMap(session);
    }

    @Transactional
    public Map<String, Object> endCallSession(Customer customer, String callReference, int durationSeconds, String notes) {
        SupportCallSession session = supportCallSessionRepository
                .findByCallReferenceAndCustomerId(callReference.trim(), customer.getId())
                .orElseThrow(() -> new ResourceNotFoundException("Support call session not found."));

        session.setStatus("ENDED");
        session.setDurationSeconds(Math.max(0, durationSeconds));
        if (StringUtils.isNotBlank(notes)) {
            session.setNotes(StringUtils.left(notes.trim(), 512));
        }
        SupportCallSession saved = supportCallSessionRepository.save(session);
        auditService.record(customer.getIdentity().getId(), "SUPPORT_CALL_ENDED",
                "SUPPORT_CALL", callReference, "Duration=" + saved.getDurationSeconds() + "s");
        return toCallSessionMap(saved);
    }

    @Transactional
    public Map<String, Object> requestCallback(Customer customer, String callbackPhone, String reason) {
        String phone = StringUtils.defaultIfBlank(callbackPhone, customer.getPhone()).trim();
        if (StringUtils.isBlank(phone)) {
            throw new ValidationException("A valid phone number is required for callback scheduling.");
        }
        String callRef = "CBK-" + CodeGenerationUtil.generateNumericString(8);
        SupportCallSession session = supportCallSessionRepository.save(SupportCallSession.builder()
                .callReference(callRef)
                .customer(customer)
                .channel("CALLBACK")
                .queueName("PRIORITY_CALLBACK")
                .status("CALLBACK_REQUESTED")
                .callbackPhone(phone)
                .notes(StringUtils.left(StringUtils.defaultString(reason).trim(), 512))
                .build());

        customerNotificationService.publish(customer.getIdentity(),
                "Support Callback Scheduled",
                "Callback request " + callRef + " has been queued for " + phone + ".",
                "account");
        auditService.record(customer.getIdentity().getId(), "SUPPORT_CALLBACK_REQUESTED",
                "SUPPORT_CALL", callRef, phone);

        return toCallSessionMap(session);
    }

    private boolean relayToSupportDeskWebhook(
            String ticketNumber,
            Customer customer,
            String category,
            SupportTicketRequest req,
            String recipient) {
        try {
            SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
            factory.setConnectTimeout(Duration.ofSeconds(5));
            factory.setReadTimeout(Duration.ofSeconds(10));
            RestClient.builder()
                    .requestFactory(factory)
                    .build()
                    .post()
                    .uri(supportProperties.webhookUrl().trim())
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(Map.of(
                            "ticketNumber", ticketNumber,
                            "customerName", StringUtils.defaultString(customer.getFullName()),
                            "customerEmail", StringUtils.defaultString(customer.getEmail()),
                            "recipientEmail", recipient,
                            "category", category,
                            "subject", req.getSubject().trim(),
                            "messageBody", req.getMessageBody().trim()))
                    .retrieve()
                    .toBodilessEntity();
            return true;
        } catch (Exception ex) {
            log.warn("Support desk webhook relay failed for ticket={}: {}", ticketNumber, ex.getMessage());
            return false;
        }
    }

    private Map<String, Object> toDisputeMap(DisputeTicket d) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", d.getTicketNumber());
        m.put("ticketNumber", d.getTicketNumber());
        m.put("reference", d.getTransactionReference());
        m.put("category", d.getCategory());
        m.put("description", StringUtils.defaultString(d.getDescription()));
        m.put("amount", BigDecimal.valueOf(d.getDisputedAmount(), 2));
        m.put("currency", d.getCurrency());
        m.put("status", d.getStatus());
        m.put("createdAt", d.getCreatedOn());
        return m;
    }

    private Map<String, Object> toSupportTicketMap(SupportTicket s) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", s.getTicketNumber());
        m.put("ticketNumber", s.getTicketNumber());
        m.put("reference", s.getSubject());
        m.put("subject", s.getSubject());
        m.put("category", s.getCategory());
        m.put("description", s.getMessageBody());
        m.put("recipientEmail", s.getRecipientEmail());
        m.put("deliveryChannel", s.getDeliveryChannel());
        m.put("deliveryStatus", s.getDeliveryStatus());
        m.put("amount", 0.0);
        m.put("status", s.getStatus());
        m.put("createdAt", s.getCreatedOn());
        return m;
    }

    private Map<String, Object> toCallSessionMap(SupportCallSession c) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("callReference", c.getCallReference());
        m.put("channel", c.getChannel());
        m.put("queueName", c.getQueueName());
        m.put("status", c.getStatus());
        m.put("durationSeconds", c.getDurationSeconds());
        m.put("hotline", supportProperties.hotline());
        m.put("voipProvider", supportProperties.voipProvider());
        m.put("callbackPhone", StringUtils.defaultString(c.getCallbackPhone()));
        m.put("createdAt", c.getCreatedOn());
        return m;
    }
}
