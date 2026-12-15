package io.tranzfa.core.support.service;

import io.tranzfa.core.audit.service.AuditService;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.model.entity.Identity;
import io.tranzfa.core.auth.service.CustomerNotificationService;
import io.tranzfa.core.config.SupportProperties;
import io.tranzfa.core.support.dto.DisputeCreateRequest;
import io.tranzfa.core.support.dto.SupportTicketRequest;
import io.tranzfa.core.support.model.entity.DisputeTicket;
import io.tranzfa.core.support.model.entity.SupportCallSession;
import io.tranzfa.core.support.model.entity.SupportTicket;
import io.tranzfa.core.support.repository.DisputeTicketRepository;
import io.tranzfa.core.support.repository.SupportCallSessionRepository;
import io.tranzfa.core.support.repository.SupportTicketRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.Map;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class SupportServiceTest {

    @Mock private DisputeTicketRepository disputeTicketRepository;
    @Mock private SupportTicketRepository supportTicketRepository;
    @Mock private SupportCallSessionRepository supportCallSessionRepository;
    @Mock private CustomerNotificationService customerNotificationService;
    @Mock private AuditService auditService;

    private SupportService supportService;
    private Customer customer;

    @BeforeEach
    void setUp() {
        SupportProperties props = new SupportProperties("support@tranzfa.ng", "+234 700 872 6932", "", "tranzfa-rtc");
        supportService = new SupportService(
                disputeTicketRepository, supportTicketRepository, supportCallSessionRepository,
                customerNotificationService, auditService, props);

        Identity identity = Identity.builder().publicId("id_sup_1").build();
        identity.setId(1L);
        customer = Customer.builder()
                .identity(identity)
                .firstName("Chidi")
                .lastName("Okonkwo")
                .phone("+2348031234567")
                .email("chidi@tranzfa.ng")
                .build();
        customer.setId(15L);
    }

    @Test
    @DisplayName("Should persist dispute ticket and notify customer")
    void shouldPersistDisputeTicket() {
        when(disputeTicketRepository.save(any(DisputeTicket.class))).thenAnswer(inv -> inv.getArgument(0));

        Map<String, Object> res = supportService.createDispute(customer, DisputeCreateRequest.builder()
                .reference("TZF-998811")
                .category("Failed Bank Transfer")
                .description("Debited without beneficiary credit")
                .amount(15000.0)
                .build());

        assertThat(res.get("ticketNumber").toString()).startsWith("DSP-");
        assertThat(res.get("status")).isEqualTo("OPEN");
        verify(auditService).record(any(), any(), any(), any(), any());
    }

    @Test
    @DisplayName("Should persist support email ticket and track in-app call lifecycle")
    void shouldPersistSupportTicketAndCallSession() {
        when(supportTicketRepository.save(any(SupportTicket.class))).thenAnswer(inv -> inv.getArgument(0));
        when(supportCallSessionRepository.save(any(SupportCallSession.class))).thenAnswer(inv -> inv.getArgument(0));

        Map<String, Object> ticket = supportService.submitSupportTicket(customer, SupportTicketRequest.builder()
                .category("Account & App Support")
                .subject("Pending NIP Reversal")
                .messageBody("Please investigate my pending transfer.")
                .build());

        assertThat(ticket.get("ticketNumber").toString()).startsWith("SUP-");
        assertThat(ticket.get("deliveryStatus")).isEqualTo("QUEUED_IN_DESK");

        Map<String, Object> call = supportService.startCallSession(customer, "GENERAL_SUPPORT", "IN_APP_VOICE");
        String callRef = call.get("callReference").toString();
        assertThat(callRef).startsWith("CALL-");
        assertThat(call.get("status")).isEqualTo("CONNECTED");

        when(supportCallSessionRepository.findByCallReferenceAndCustomerId(callRef, 15L))
                .thenReturn(Optional.of(SupportCallSession.builder()
                        .callReference(callRef)
                        .customer(customer)
                        .channel("IN_APP_VOICE")
                        .queueName("GENERAL_SUPPORT")
                        .build()));

        Map<String, Object> ended = supportService.endCallSession(customer, callRef, 42, "Resolved");
        assertThat(ended.get("status")).isEqualTo("ENDED");
        assertThat(ended.get("durationSeconds")).isEqualTo(42);
    }
}
