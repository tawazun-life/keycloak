package com.interopify.keycloak.mfa;

import java.util.List;

import org.keycloak.Config;
import org.keycloak.authentication.Authenticator;
import org.keycloak.authentication.AuthenticatorFactory;
import org.keycloak.models.AuthenticationExecutionModel.Requirement;
import org.keycloak.models.KeycloakSession;
import org.keycloak.models.KeycloakSessionFactory;
import org.keycloak.provider.ProviderConfigProperty;
import org.keycloak.provider.ProviderConfigurationBuilder;

/** Registers the {@link InteropifyMfaPolicyAuthenticator} as the "Interopify MFA policy" flow step. */
public final class InteropifyMfaPolicyAuthenticatorFactory implements AuthenticatorFactory {

    public static final String PROVIDER_ID = "interopify-mfa-policy";

    private static final InteropifyMfaPolicyAuthenticator SINGLETON = new InteropifyMfaPolicyAuthenticator();

    private static final Requirement[] REQUIREMENT_CHOICES = { Requirement.REQUIRED, Requirement.DISABLED };

    private static final List<ProviderConfigProperty> CONFIG_PROPERTIES = ProviderConfigurationBuilder.create()
            .property()
                .name(MfaPolicy.ALL_USERS)
                .label("Require for all users")
                .helpText("Every user must set up and use an authenticator app. Turn off to require one only from"
                        + " the roles and organizations below.")
                .type(ProviderConfigProperty.BOOLEAN_TYPE)
                .defaultValue(Boolean.toString(MfaPolicy.DEFAULT.allUsers()))
                .add()
            .property()
                .name(MfaPolicy.ROLES)
                .label("Require for roles")
                .helpText("Realm roles, or client roles as client-id.role-name. Users who hold any of them, directly,"
                        + " through a composite role or through a group, must use an authenticator app.")
                .type(ProviderConfigProperty.MULTIVALUED_STRING_TYPE)
                .add()
            .property()
                .name(MfaPolicy.ORGANIZATION_ATTRIBUTE)
                .label("Organization attribute")
                .helpText("Members of an enabled organization that has this attribute set to 'true' must use an"
                        + " authenticator app. Leave empty to ignore organizations.")
                .type(ProviderConfigProperty.STRING_TYPE)
                .defaultValue(MfaPolicy.DEFAULT_ORGANIZATION_ATTRIBUTE)
                .add()
            .property()
                .name(MfaPolicy.RECOVERY_CODES)
                .label("Require recovery codes")
                .helpText("Users who must use an authenticator app also generate recovery codes, so they can sign in"
                        + " if they lose their phone.")
                .type(ProviderConfigProperty.BOOLEAN_TYPE)
                .defaultValue(Boolean.toString(MfaPolicy.DEFAULT.recoveryCodes()))
                .add()
            .build();

    @Override
    public String getId() {
        return PROVIDER_ID;
    }

    @Override
    public String getDisplayType() {
        return "Interopify MFA policy";
    }

    @Override
    public String getHelpText() {
        return "Makes the users this policy selects set up an authenticator app and recovery codes after they sign in."
                + " Place it after the password step and the OTP step that asks for a code.";
    }

    @Override
    public String getReferenceCategory() {
        // Not a credential step: it must never be offered under "Try another way".
        return null;
    }

    @Override
    public boolean isConfigurable() {
        return true;
    }

    @Override
    public Requirement[] getRequirementChoices() {
        return REQUIREMENT_CHOICES;
    }

    @Override
    public boolean isUserSetupAllowed() {
        return false;
    }

    @Override
    public List<ProviderConfigProperty> getConfigProperties() {
        return CONFIG_PROPERTIES;
    }

    @Override
    public Authenticator create(KeycloakSession session) {
        return SINGLETON;
    }

    @Override
    public void init(Config.Scope config) {
    }

    @Override
    public void postInit(KeycloakSessionFactory factory) {
    }

    @Override
    public void close() {
    }
}
