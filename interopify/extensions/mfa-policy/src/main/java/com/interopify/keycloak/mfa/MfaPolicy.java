package com.interopify.keycloak.mfa;

import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.regex.Pattern;

import org.keycloak.models.Constants;

/**
 * Which users must sign in with an authenticator app, as configured on the
 * {@value InteropifyMfaPolicyAuthenticatorFactory#PROVIDER_ID} execution.
 *
 * @param allUsers every user must use an authenticator app
 * @param roles realm roles, or client roles as {@code client-id.role-name}, whose holders must use one
 * @param organizationAttribute members of an organization with this attribute set to {@code true}
 *        must use one; empty to ignore organizations
 * @param recoveryCodes users who must use an authenticator app must also keep recovery codes
 */
record MfaPolicy(boolean allUsers, List<String> roles, String organizationAttribute, boolean recoveryCodes) {

    static final String ALL_USERS = "mfa-all-users";
    static final String ROLES = "mfa-roles";
    static final String ORGANIZATION_ATTRIBUTE = "mfa-organization-attribute";
    static final String RECOVERY_CODES = "mfa-recovery-codes";

    static final String DEFAULT_ORGANIZATION_ATTRIBUTE = "mfa-required";

    /** Applies when the execution has no configuration: the strictest policy. */
    static final MfaPolicy DEFAULT = new MfaPolicy(true, List.of(), DEFAULT_ORGANIZATION_ATTRIBUTE, true);

    private static final Pattern DELIMITER = Pattern.compile(Pattern.quote(Constants.CFG_DELIMITER));

    MfaPolicy {
        roles = List.copyOf(roles);
        organizationAttribute = organizationAttribute == null ? "" : organizationAttribute.trim();
    }

    static MfaPolicy fromConfig(Map<String, String> config) {
        if (config == null) {
            return DEFAULT;
        }
        String organizationAttribute = config.get(ORGANIZATION_ATTRIBUTE);
        return new MfaPolicy(
                toBoolean(config.get(ALL_USERS), DEFAULT.allUsers()),
                toList(config.get(ROLES)),
                organizationAttribute == null ? DEFAULT_ORGANIZATION_ATTRIBUTE : organizationAttribute,
                toBoolean(config.get(RECOVERY_CODES), DEFAULT.recoveryCodes()));
    }

    /** Whether an organization with these attributes requires an authenticator app from its members. */
    boolean flagsOrganization(Map<String, List<String>> attributes) {
        if (organizationAttribute.isEmpty() || attributes == null) {
            return false;
        }
        List<String> values = attributes.get(organizationAttribute);
        return values != null && values.stream().anyMatch(value -> value != null && "true".equalsIgnoreCase(value.trim()));
    }

    private static boolean toBoolean(String value, boolean defaultValue) {
        return value == null || value.isBlank() ? defaultValue : Boolean.parseBoolean(value.trim());
    }

    private static List<String> toList(String value) {
        if (value == null || value.isBlank()) {
            return List.of();
        }
        return Arrays.stream(DELIMITER.split(value))
                .map(String::trim)
                .filter(role -> !role.isEmpty())
                .distinct()
                .toList();
    }
}
