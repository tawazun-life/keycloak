package com.interopify.keycloak.mfa;

import org.keycloak.authentication.AuthenticationFlowContext;
import org.keycloak.authentication.AuthenticationFlowError;
import org.keycloak.authentication.Authenticator;
import org.keycloak.models.AuthenticatorConfigModel;
import org.keycloak.models.KeycloakSession;
import org.keycloak.models.OrganizationModel;
import org.keycloak.models.RealmModel;
import org.keycloak.models.RequiredActionProviderModel;
import org.keycloak.models.RoleModel;
import org.keycloak.models.SubjectCredentialManager;
import org.keycloak.models.UserModel;
import org.keycloak.models.UserModel.RequiredAction;
import org.keycloak.models.credential.OTPCredentialModel;
import org.keycloak.models.credential.RecoveryAuthnCodesCredentialModel;
import org.keycloak.models.utils.KeycloakModelUtils;
import org.keycloak.organization.OrganizationProvider;

import org.jboss.logging.Logger;

/**
 * Makes users whom the {@link MfaPolicy} selects set up an authenticator app (TOTP) and recovery codes.
 *
 * <p>It runs after the password step and never shows a page itself. Users who already have an
 * authenticator app are asked for a code by the OTP step of the flow. For users who have not set one
 * up, it adds the {@code CONFIGURE_TOTP} and {@code CONFIGURE_RECOVERY_AUTHN_CODES} required actions to
 * the authentication session, so the setup pages follow the sign-in and cannot be skipped. The actions
 * are added to the session rather than the user, so a policy change takes effect at the next sign-in.
 */
final class InteropifyMfaPolicyAuthenticator implements Authenticator {

    private static final Logger LOG = Logger.getLogger(InteropifyMfaPolicyAuthenticator.class);

    @Override
    public void authenticate(AuthenticationFlowContext context) {
        RealmModel realm = context.getRealm();
        UserModel user = context.getUser();
        AuthenticatorConfigModel config = context.getAuthenticatorConfig();
        MfaPolicy policy = MfaPolicy.fromConfig(config == null ? null : config.getConfig());

        if (!appliesTo(policy, context.getSession(), realm, user)) {
            context.success();
            return;
        }

        SubjectCredentialManager credentials = user.credentialManager();
        if (!credentials.isConfiguredFor(OTPCredentialModel.TYPE)) {
            if (!isEnabled(realm, RequiredAction.CONFIGURE_TOTP)) {
                // Fail closed: without the setup page the user would sign in with a password only.
                LOG.errorf("Realm '%s' requires an authenticator app for user %s, but the %s required action is disabled",
                        realm.getName(), user.getId(), RequiredAction.CONFIGURE_TOTP);
                context.failure(AuthenticationFlowError.CREDENTIAL_SETUP_REQUIRED);
                return;
            }
            context.getAuthenticationSession().addRequiredAction(RequiredAction.CONFIGURE_TOTP);
        }

        if (policy.recoveryCodes() && !credentials.isConfiguredFor(RecoveryAuthnCodesCredentialModel.TYPE)) {
            if (isEnabled(realm, RequiredAction.CONFIGURE_RECOVERY_AUTHN_CODES)) {
                context.getAuthenticationSession().addRequiredAction(RequiredAction.CONFIGURE_RECOVERY_AUTHN_CODES);
            } else {
                // Recovery codes are a fallback, not the second factor: sign-in goes on without them.
                LOG.warnf("Realm '%s' requires recovery codes, but the %s required action is disabled",
                        realm.getName(), RequiredAction.CONFIGURE_RECOVERY_AUTHN_CODES);
            }
        }

        context.success();
    }

    static boolean appliesTo(MfaPolicy policy, KeycloakSession session, RealmModel realm, UserModel user) {
        if (policy.allUsers()) {
            return true;
        }
        for (String roleName : policy.roles()) {
            RoleModel role = KeycloakModelUtils.getRoleFromString(session, realm, roleName);
            if (role == null) {
                LOG.warnf("MFA policy of realm '%s' names role '%s', which does not exist", realm.getName(), roleName);
            } else if (user.hasRole(role)) {
                return true;
            }
        }
        return isMemberOfFlaggedOrganization(policy, session, realm, user);
    }

    private static boolean isMemberOfFlaggedOrganization(MfaPolicy policy, KeycloakSession session, RealmModel realm,
            UserModel user) {
        if (policy.organizationAttribute().isEmpty() || !realm.isOrganizationsEnabled()) {
            return false;
        }
        OrganizationProvider organizations = session.getProvider(OrganizationProvider.class);
        return organizations != null && organizations.getByMember(user)
                .filter(OrganizationModel::isEnabled)
                .anyMatch(organization -> policy.flagsOrganization(organization.getAttributes()));
    }

    private static boolean isEnabled(RealmModel realm, RequiredAction action) {
        RequiredActionProviderModel model = realm.getRequiredActionProviderByAlias(action.name());
        return model != null && model.isEnabled();
    }

    @Override
    public void action(AuthenticationFlowContext context) {
        // authenticate() never shows a page, so there is no form submission to handle.
    }

    @Override
    public boolean requiresUser() {
        return true;
    }

    @Override
    public boolean configuredFor(KeycloakSession session, RealmModel realm, UserModel user) {
        return true;
    }

    @Override
    public void setRequiredActions(KeycloakSession session, RealmModel realm, UserModel user) {
        // authenticate() adds the required actions to the authentication session.
    }

    @Override
    public void close() {
    }
}
