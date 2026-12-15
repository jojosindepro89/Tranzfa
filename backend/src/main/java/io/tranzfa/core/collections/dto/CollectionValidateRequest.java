package io.tranzfa.core.collections.dto;

import jakarta.validation.constraints.NotBlank;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CollectionValidateRequest {

    @NotBlank(message = "Collection group code is required")
    private String groupCode;

    @NotBlank(message = "Biller code is required")
    private String billerCode;

    @NotBlank(message = "RRR or reference is required")
    private String reference;
}
