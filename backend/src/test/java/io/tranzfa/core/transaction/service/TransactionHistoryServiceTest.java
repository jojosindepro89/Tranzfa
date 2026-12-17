package io.tranzfa.core.transaction.service;

import io.tranzfa.core.account.model.entity.Account;
import io.tranzfa.core.account.model.enums.AccountStatus;
import io.tranzfa.core.account.model.enums.AccountType;
import io.tranzfa.core.account.repository.AccountRepository;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.model.entity.Identity;
import io.tranzfa.core.transaction.dto.RecordActivityRequest;
import io.tranzfa.core.transaction.model.entity.BankTransaction;
import io.tranzfa.core.transaction.repository.BankTransactionRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class TransactionHistoryServiceTest {

    @Mock
    private BankTransactionRepository bankTransactionRepository;
    @Mock
    private AccountRepository accountRepository;

    private TransactionHistoryService service;
    private Customer customer;
    private Account ngnAccount;

    @BeforeEach
    void setUp() {
        service = new TransactionHistoryService(bankTransactionRepository, accountRepository);
        Identity id = Identity.builder().publicId("usr_tx_1").build();
        id.setId(1L);
        customer = Customer.builder().identity(id).firstName("Joseph").lastName("Bassey").build();
        customer.setId(3L);
        ngnAccount = Account.builder()
                .customer(customer)
                .accountNumber("9000000003")
                .currency("NGN")
                .accountType(AccountType.SAVINGS)
                .status(AccountStatus.ACTIVE)
                .availableBalance(1_000_000_000L)
                .ledgerBalance(1_000_000_000L)
                .build();
        ngnAccount.setId(2L);
    }

    @Test
    @DisplayName("Should map recent transactions across NGN and crypto cleanly")
    void shouldListRecentTransactions() {
        BankTransaction usdcTx = BankTransaction.builder()
                .reference("DIG-9911")
                .idempotencyKey("DIG-9911")
                .customer(customer)
                .account(ngnAccount)
                .amount(5_000L)
                .fee(10L)
                .currency("USDC")
                .type("DEBIT")
                .category("STABLECOIN_WITHDRAWAL")
                .title("USDC Send")
                .narration("Solana")
                .status("COMPLETED")
                .recipientName("9xWallet")
                .build();
        usdcTx.setId(10L);
        usdcTx.setCreatedOn(Instant.now());

        when(bankTransactionRepository.findTop50ByCustomerIdOrderByCreatedOnDesc(3L))
                .thenReturn(List.of(usdcTx));

        List<Map<String, Object>> list = service.listRecentTransactions(customer);
        assertThat(list).hasSize(1);
        assertThat(list.get(0).get("currency")).isEqualTo("USDC");
        assertThat(list.get(0).get("amount")).isEqualTo(50.0);
        assertThat(list.get(0).get("isIncome")).isEqualTo(false);
    }

    @Test
    @DisplayName("Should record generated invoice activity safely without modifying balances")
    void shouldRecordNonMonetaryInvoiceActivity() {
        when(accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(3L, "NGN"))
                .thenReturn(Optional.of(ngnAccount));
        when(bankTransactionRepository.findByReference("TZF-INV-204")).thenReturn(Optional.empty());
        when(bankTransactionRepository.save(any(BankTransaction.class))).thenAnswer(inv -> inv.getArgument(0));

        Map<String, Object> item = service.recordNonMonetaryActivity(customer, RecordActivityRequest.builder()
                .reference("TZF-INV-204")
                .title("Invoice Created • TZF-INV-204")
                .subtitle("Acme Nigeria Ltd • Pending Payment")
                .category("INVOICE")
                .currency("NGN")
                .amount(125000.0)
                .status("PENDING")
                .recipientName("Acme Nigeria Ltd")
                .build());

        assertThat(item.get("type")).isEqualTo("ACTIVITY");
        assertThat(item.get("category")).isEqualTo("INVOICE");
        assertThat(item.get("amount")).isEqualTo(125000.0);
    }
}
