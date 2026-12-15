package io.tranzfa.core.global.repository;

import io.tranzfa.core.global.model.entity.CryptoDepositAddress;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;

@Repository
public interface CryptoDepositAddressRepository extends JpaRepository<CryptoDepositAddress, Long> {
    Optional<CryptoDepositAddress> findByCustomerIdAndAssetAndNetwork(Long customerId, String asset, String network);
}
