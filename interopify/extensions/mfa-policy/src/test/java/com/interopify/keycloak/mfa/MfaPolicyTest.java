package com.interopify.keycloak.mfa;

import java.util.List;
import java.util.Map;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

class MfaPolicyTest {

    @Test
    void missingConfigurationRequiresMfaForEveryone() {
        MfaPolicy policy = MfaPolicy.fromConfig(null);

        assertTrue(policy.allUsers());
        assertTrue(policy.recoveryCodes());
        assertEquals(List.of(), policy.roles());
        assertEquals(MfaPolicy.DEFAULT_ORGANIZATION_ATTRIBUTE, policy.organizationAttribute());
    }

    @Test
    void absentKeysKeepTheStrictDefaults() {
        MfaPolicy policy = MfaPolicy.fromConfig(Map.of(MfaPolicy.ROLES, "platform-admin"));

        assertTrue(policy.allUsers());
        assertTrue(policy.recoveryCodes());
    }

    @Test
    void readsRolesFromTheMultivaluedDelimiter() {
        MfaPolicy policy = MfaPolicy.fromConfig(Map.of(
                MfaPolicy.ALL_USERS, "false",
                MfaPolicy.ROLES, " platform-admin ##surgical-app.physician####platform-admin",
                MfaPolicy.RECOVERY_CODES, "false"));

        assertFalse(policy.allUsers());
        assertFalse(policy.recoveryCodes());
        assertEquals(List.of("platform-admin", "surgical-app.physician"), policy.roles());
    }

    @Test
    void flagsOrganizationsWhoseAttributeIsTrue() {
        MfaPolicy policy = MfaPolicy.fromConfig(Map.of(MfaPolicy.ALL_USERS, "false"));

        assertTrue(policy.flagsOrganization(Map.of("mfa-required", List.of("TRUE"))));
        assertTrue(policy.flagsOrganization(Map.of("mfa-required", List.of("no", " true "))));
        assertFalse(policy.flagsOrganization(Map.of("mfa-required", List.of("false"))));
        assertFalse(policy.flagsOrganization(Map.of("other", List.of("true"))));
        assertFalse(policy.flagsOrganization(null));
    }

    @Test
    void emptyOrganizationAttributeIgnoresOrganizations() {
        MfaPolicy policy = MfaPolicy.fromConfig(Map.of(MfaPolicy.ORGANIZATION_ATTRIBUTE, "  "));

        assertEquals("", policy.organizationAttribute());
        assertFalse(policy.flagsOrganization(Map.of("mfa-required", List.of("true"))));
    }
}
