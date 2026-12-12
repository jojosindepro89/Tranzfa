package io.tranzfa.core.common.util;

import java.security.SecureRandom;

public final class CodeGenerationUtil {

    private static final SecureRandom RANDOM = new SecureRandom();

    private CodeGenerationUtil() {
    }

    /**
     * Generates a 6-digit numeric OTP code.
     */
    public static String generate6DigitOtp() {
        int code = 100_000 + RANDOM.nextInt(900_000);
        return String.valueOf(code);
    }

    /**
     * Generates a numeric string of specified length.
     */
    public static String generateNumericString(int length) {
        StringBuilder sb = new StringBuilder(length);
        for (int i = 0; i < length; i++) {
            sb.append(RANDOM.nextInt(10));
        }
        return sb.toString();
    }

    /**
     * Generates a numeric OTP code of specified length.
     */
    public static String generateOtp(int length) {
        return generateNumericString(length);
    }

    /**
     * Generates a public UUID-based ID with prefix (e.g. id_cust_...).
     */
    public static String generatePublicId(String prefix) {
        return prefix + java.util.UUID.randomUUID().toString().replace("-", "");
    }
}
