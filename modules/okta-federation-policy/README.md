# okta-federation-policy

Okta half of the cross-IdP federation repo: OIDC web app (authorization
code + PKCE, filtered groups claim) and SAML app for Entra ID enterprise
SSO (signed response + assertion, SHA-256), a shared app sign-on policy
requiring phishing-resistant 2FA, and an optional default-off inbound
SAML IdP trusting Entra ID with JIT/account-linking disabled.

See the [root README](../../README.md) for architecture, rollout, and
troubleshooting. No secrets or certificate material are accepted or
produced by this module.
