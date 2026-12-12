package io.tranzfa.core.transaction.repository;

import io.tranzfa.core.transaction.model.entity.BankTransaction;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.Instant;
import java.util.List;
import java.util.Optional;

@Repository
public interface BankTransactionRepository extends JpaRepository<BankTransaction, Long> {

    Optional<BankTransaction> findByIdempotencyKey(String idempotencyKey);

    Optional<BankTransaction> findByReference(String reference);

    List<BankTransaction> findTop50ByCustomerIdOrderByCreatedOnDesc(Long customerId);

    @Query("""
            SELECT COALESCE(SUM(t.amount), 0)
            FROM BankTransaction t
            WHERE t.account.id = :accountId
              AND t.type = 'DEBIT'
              AND t.status IN ('PENDING', 'PROCESSING', 'COMPLETED')
              AND t.createdOn >= :since
            """)
    long sumDailyDebitMinor(@Param("accountId") Long accountId, @Param("since") Instant since);
}
