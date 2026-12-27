# Cross-IdP Federation & Zero-Trust Policy (Terraform)

Federation and policy-as-code across **Microsoft Entra ID** and **Okta**:
the same sample workforce portal is registered as an OIDC app in both
tenants, Okta acts as a SAML identity provider for Entra ID enterprise SSO,
and both sides enforce phishing-resistant authentication through policy —
Entra Conditional Access (report-only by default) and an Okta app sign-on
policy. An optional, default-off inbound SAML trust (Entra ID → Okta) is
included for review.

> **Honest scope:** this is a portfolio/demo configuration with placeholder
> tenant, domain, and network values. It is written to production-minded
> standards (least privilege, safe rollout, no secrets in code) but has not
> been applied to a production tenant. Review every placeholder before use.

## What it builds

| Area | Resources |
| --- | --- |
| Entra ID app | App registration (authorization code flow, implicit grant off), app roles `Portal.Reader` / `Portal.Admin` with stable UUIDs, security-group claim, optional `email`/`groups` claims, enterprise application with assignment required |
| Entra ID claims | Claims mapping policy emitting `department` and `employee_id`, assigned to the portal service principal |
| Entra ID policy | Break-glass exclusion group (membership **not** managed by Terraform), trusted office named location, phishing-resistant authentication strength (FIDO2, Windows Hello for Business, CBA multi-factor), Conditional Access CA001–CA003 in report-only mode by default |
| Okta OIDC | Web app: authorization code + PKCE required, filtered `groups` claim (`portal-*` only), post-logout redirects |
| Okta SAML | SAML 2.0 app representing Entra ID enterprise SSO: signed response **and** assertion, RSA-SHA256/SHA-256, NameID = email, attributes for email/name/department/groups |
| Okta policy | App sign-on (authentication) policy + rule: password + phishing-resistant possession factor with user verification, 12-hour re-authentication, applied to both apps |
| Optional | Inbound SAML IdP trusting Entra ID into Okta — **default off**, created `INACTIVE`, JIT provisioning and account linking disabled |

## Architecture

```mermaid
flowchart LR
    user([Workforce user<br/>FIDO2 / WHfB / CBA])
    portal[Sample workforce portal<br/>portal.example.com]

    subgraph entra[Microsoft Entra ID]
        entraApp[App registration +<br/>enterprise app<br/>app roles, claims mapping]
        ca[Conditional Access CA001-CA003<br/>report-only by default]
        strength[Authentication strength:<br/>phishing-resistant only]
        bg[Break-glass exclusion group<br/>membership managed manually]
        loc[Trusted office<br/>named location]
    end

    subgraph okta[Okta]
        oidc[OIDC web app<br/>code + PKCE, groups claim]
        saml[SAML app<br/>Entra ID enterprise SSO]
        oktaPol[App sign-on policy<br/>phishing-resistant 2FA]
        inbound[Inbound SAML IdP<br/>Entra ID - default OFF]
    end

    user -->|OIDC authorization code| portal
    portal -->|federates to| entraApp
    portal -->|federates to| oidc
    ca --> strength
    ca -.->|excludes| bg
    ca -.->|device policy outside| loc
    oktaPol --> oidc
    oktaPol --> saml
    saml -->|signed SAML assertion| entra
    entra -.->|optional inbound trust| inbound
```

```mermaid
sequenceDiagram
    actor U as User
    participant P as Portal
    participant I as IdP (Entra ID or Okta)
    participant Pol as Policy engine (CA / sign-on policy)
    U->>P: Open portal
    P->>I: Authorization request (code flow + PKCE, state, nonce)
    I->>Pol: Evaluate user, device, location, client type
    alt Legacy client or policy block
        Pol-->>U: Blocked (CA002) / step-up required
    else Phishing-resistant factor required
        Pol-->>U: FIDO2 / Windows Hello / CBA challenge
        U->>I: WebAuthn assertion (origin-bound, phishing-resistant)
    end
    I-->>P: Authorization code
    P->>I: Code + PKCE verifier at token endpoint
    I-->>P: ID token (iss, aud, sub, groups/roles, amr, auth_time)
    P->>P: Validate signature, iss, aud, exp, nonce; authorize on roles/groups
    P-->>U: Session established
```

## Repository layout

```text
.
├── main.tf / variables.tf / outputs.tf   # deployable root, wires both modules
├── providers.tf                          # auth from environment / OIDC only
├── versions.tf                           # Terraform + provider pins, partial backend
├── backend.hcl.example                   # azurerm state backend (Entra ID auth)
├── terraform.tfvars.example              # non-secret placeholders only
├── modules/
│   ├── entra-federation-policy/          # app, claims, CA, auth strength, break-glass
│   └── okta-federation-policy/           # OIDC app, SAML app, sign-on policy, inbound IdP
└── .github/workflows/terraform-validate.yml
```

## Prerequisites, licensing, permissions

- Terraform `>= 1.9, < 2.0`; providers `hashicorp/azuread ~> 3.0`,
  `okta/okta ~> 8.0` (pinned in `.terraform.lock.hcl`).
- **Entra ID:** Conditional Access and authentication strengths require
  **Entra ID P1** (P2 recommended for risk-based policies and reporting).
  Certificate-based authentication and FIDO2 must be enabled in the
  authentication methods policy before enforcing CA001, and users must be
  registered for a phishing-resistant method first.
- **Okta:** app sign-on policies with authenticator constraints require the
  **MFA** feature (Adaptive MFA / Identity Engine); WebAuthn/FIDO2
  authenticators must be enrolled before the rule can be satisfied.
- **Deploy identity (Entra ID):** a workload identity (OIDC federation from
  CI) or admin account with Microsoft Graph application permissions scoped
  to what this repo manages, e.g. `Application.ReadWrite.All`,
  `Group.ReadWrite.All`, `Policy.ReadWrite.ConditionalAccess`,
  `Policy.ReadWrite.AuthenticationMethod`, `Policy.ReadWrite.ApplicationConfiguration`
  (claims mapping). Grant the minimum your tenant's review accepts and
  prefer Privileged Identity Management for human operators.
- **Deploy identity (Okta):** an OAuth 2.0 service app using
  `private_key_jwt` with least-privilege scopes (e.g. `okta.apps.manage`,
  `okta.policies.manage`, `okta.idps.manage` only if inbound federation is
  enabled). Avoid long-lived SSWS API tokens; if one is unavoidable in a
  dev org, scope it to a dedicated admin role and rotate it.

## State and secret handling

- **Remote state:** partial `azurerm` backend; environment values are
  supplied with `terraform init -backend-config=backend.hcl`
  (see `backend.hcl.example`). `use_azuread_auth = true` means no storage
  account keys. Use a dedicated container/key per repo, private networking,
  blob versioning, and access logging — state contains identity metadata
  (object IDs, policy definitions) and must be treated as sensitive.
- **No secrets in code:** no client secrets, API tokens, private keys, or
  certificates appear in `.tf`/`.tfvars` files or outputs. The Okta OIDC
  client secret is generated by Okta and moved to a secret store out of
  band (or replaced with `private_key_jwt` + published JWKS where the app
  supports it). The inbound-federation signing certificate is uploaded to
  Okta out of band; only its `kid` is referenced.
- **Provider auth:** Entra ID via OIDC workload identity federation
  (`ARM_USE_OIDC=true` + `ARM_CLIENT_ID`/`ARM_TENANT_ID`/`ARM_SUBSCRIPTION_ID`)
  or `az login` locally. Okta via `OKTA_ORG_NAME`, `OKTA_BASE_URL`,
  `OKTA_API_CLIENT_ID`, `OKTA_API_PRIVATE_KEY_ID`, `OKTA_API_PRIVATE_KEY`
  (injected from a secret store), and `OKTA_API_SCOPES`.
- `.gitignore` excludes state, real `.tfvars`, `backend.hcl`, plan files,
  and key material. CI validation uses **no cloud credentials at all**.

## Quickstart (plan-only)

```bash
cp terraform.tfvars.example terraform.tfvars   # replace every placeholder
cp backend.hcl.example backend.hcl             # replace placeholders

terraform fmt -recursive
terraform init -backend=false                  # validate without state/credentials
terraform validate

# With credentials in the environment and placeholders replaced:
terraform init -backend-config=backend.hcl
terraform plan                                 # review; do not apply blindly
```

Defaults are deliberately safe: Conditional Access is report-only, the
trusted location is the RFC 5737 documentation range `203.0.113.0/24`
(a `check` block warns until you replace it), and inbound federation is off.

## Safe Conditional Access rollout

1. **Report-only first.** Apply with
   `conditional_access_state = "enabledForReportingButNotEnforced"` and let
   the policies evaluate real sign-ins without blocking anyone.
2. **Read the sign-in logs.** In Entra ID → Sign-in logs, check the
   report-only results for CA001–CA003: who *would* be blocked, which
   legacy clients still appear (CA002), and which devices lack compliance
   signals (CA003). Fix enrolment (FIDO2/WHfB/CBA registration, Intune
   compliance, hybrid join) before enforcing anything.
3. **Pilot group.** Temporarily scope enforcement to a pilot group of IT
   and volunteer users (change `included_users` to the pilot group in a
   reviewed PR, set state to `enabled`), and confirm break-glass accounts
   are excluded and can still sign in.
4. **Enforce in stages.** Flip one policy at a time to `enabled` for all
   users — CA002 (legacy block) is usually first once legacy clients are
   gone, then CA001, then CA003. Keep the change as a small, reviewed PR so
   rollback is a revert.
5. **Monitor.** Watch sign-in logs, MFA registration reports, and helpdesk
   volume after each stage; alert on break-glass sign-ins (any use is an
   incident until proven otherwise).

### Break-glass accounts

- Create **two** cloud-only emergency accounts, excluded from every
  Conditional Access policy via the `CA-BreakGlass-Exclusion` group.
  Terraform creates the group and the exclusions; **membership is managed
  manually under dual control** — deliberately not by Terraform, so a
  routine apply can never add or remove emergency access.
- Protect each account with a **FIDO2 security key** (stored separately,
  e.g. in two safes/locations), a long random password, and no routine use.
- **Test** both accounts regularly (e.g. quarterly) and after every CA
  change; **alert** on any sign-in, password change, or group-membership
  change. Document the procedure where on-call staff can find it at 3 a.m.

## Troubleshooting

### Reading a JWT (OIDC)

Decode tokens only in a trusted local tool, and **never paste real tokens**
into websites, tickets, or chat — a bearer token is a credential until it
expires. The example below is fictional:

```json
{
  "iss": "https://login.microsoftonline.com/11111111-2222-3333-4444-555555555555/v2.0",
  "aud": "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee",
  "sub": "pairwise-subject-id-for-this-app",
  "oid": "user-object-id",
  "preferred_username": "ada@example.com",
  "groups": ["portal-readers"],
  "roles": ["Portal.Reader"],
  "department": "Engineering",
  "employee_id": "E-1042",
  "amr": ["fido", "mfa"],
  "auth_time": 1767225600,
  "iat": 1767225600,
  "exp": 1767229200,
  "nonce": "value-sent-in-the-authorization-request"
}
```

Checks when sign-in or authorization fails:

- **`iss`** exactly matches the expected tenant/org issuer (watch for
  v1.0 vs v2.0 endpoints and Okta org vs custom authorization servers).
- **`aud`** equals *this* application's client ID — a token minted for
  another app must be rejected even if the signature is valid.
- **`sub`** is the stable subject identifier (pairwise per app in Entra
  ID); use `oid`/`sub`, never email, as the account key.
- **`groups` / `roles`**: missing groups usually means the groups claim is
  not configured, the filter (`portal-*`) excluded them, or group overage
  occurred (look for `hasgroups`/`_claim_sources` and query Microsoft
  Graph). Prefer app `roles` for authorization decisions.
- **`amr`** shows how the user authenticated (e.g. `fido`, `mfa`, `pwd`);
  if phishing-resistant methods are absent, CA001 / the Okta rule is not
  being satisfied — check method registration and policy targeting.
- **`auth_time`** vs `iat`: step-up/re-authentication policies compare
  `auth_time`; a fresh token with an old `auth_time` means the user did
  not actually re-authenticate.
- Always validate signature (against the IdP JWKS, by `kid`), `exp`/`nbf`
  with small clock skew, and `nonce` on ID tokens.

### SAML assertion checklist

When Entra ID (SP) rejects an Okta assertion, capture the assertion with a
browser SAML tracer in a dev tenant and verify, in order:

1. **NameID**: format is `emailAddress` and the value matches the expected
   user identifier in the SP (immutable ID vs email mismatches are the
   classic federation failure).
2. **AudienceRestriction**: `Audience` exactly equals the SP entity ID
   (`urn:federation:MicrosoftOnline` for Entra ID) — no trailing slash or
   tenant-GUID substitutions.
3. **Recipient / Destination**: both equal the SP ACS URL for the correct
   tenant; a staging ACS URL in a production app fails here.
4. **Conditions**: `NotBefore` / `NotOnOrAfter` bracket the current time
   (assertions here live 300 seconds); check IdP/SP clock skew (NTP) before
   widening any window.
5. **Signature**: response and assertion are signed (RSA-SHA256), and the
   signing certificate thumbprint matches the certificate configured in
   the SP trust — a mismatch after rotation means the SP still trusts only
   the old certificate (see runbook below).
6. **Attributes**: `email`, `name`, `department`, and `groups` are present
   with the expected names/namespaces; group values are filtered to
   `portal-*`.

### Zero-downtime signing-certificate rotation

Applies to the Okta SAML app signing certificate (and, mirrored, to the
Entra ID certificate trusted by the inbound Okta IdP):

1. **Publish the new certificate alongside the old.** Generate/activate the
   new signing key in the IdP so metadata advertises both certificates;
   do not remove the old one yet.
2. **Update the SP trust via pull request.** Add the new certificate
   thumbprint/metadata to the relying party through the normal
   plan/review/apply path, so both certificates are trusted during the
   overlap window. (For the inbound IdP, upload the new Entra certificate
   to Okta out of band and reference its new `kid` in a PR.)
3. **Overlap window.** Keep both certificates trusted for at least the
   maximum assertion lifetime (300 s here) plus clock skew and metadata
   cache TTLs — in practice, hours to days, not minutes.
4. **Test with a pilot group.** Force fresh sign-ins for pilot users,
   confirm assertions are signed with the new key (`kid`/thumbprint) and
   accepted, and watch sign-in logs for signature-validation failures.
5. **Retire the old certificate** only after the overlap window and a
   clean pilot: remove it from the SP trust in a second PR, then deactivate
   it in the IdP. Keep the old metadata snapshot so rollback is a revert.

## Design decisions

- **Report-only by default.** Conditional Access that blocks the whole
  tenant on first apply is an outage, not a control. State is a single
  variable so promotion is a one-line, reviewable change.
- **Break-glass membership outside Terraform.** Emergency access changes
  should be rare, manual, dual-approved, and alarmed — never a side effect
  of an unrelated apply. Terraform owns the group and the exclusions only.
- **App roles over group claims for authorization.** Roles are a stable
  contract with fixed UUIDs in code; group claims are filtered
  (`portal-*`) and subject to overage, so they are a supplement, not the
  source of truth.
- **PKCE even for a confidential client**, implicit grant disabled, and
  short SAML assertion lifetime (300 s) to shrink replay windows.
- **Conservative inbound federation.** Default off, created `INACTIVE`,
  JIT provisioning and account linking disabled, no group sync. Automatic
  account linking on a weak match attribute is an account-takeover path;
  it gets enabled deliberately, after identity-matching review, or not at all.
- **Bare-GUID conversion is explicit.** The azuread provider returns Graph
  resource paths for named locations and authentication strengths, while
  Conditional Access expects bare GUIDs; the module uses `basename(...)`
  with a comment so the conversion is visible in review.
- **Small modules, typed variables, validation.** URL/CIDR/state inputs are
  validated at plan time; each module pins its own provider requirement.

## Limitations

- Placeholder values throughout (portal domain, tenant GUIDs, TEST-NET-3
  office range, Okta org). Nothing here has run against a production tenant.
- No user/group provisioning, app assignments, or authenticator enrolment —
  that lifecycle belongs in the companion JML/RBAC repo; this repo assumes
  identities and FIDO2/WHfB/CBA registration already exist.
- CA003 needs Intune compliance or hybrid-join signals to be meaningful;
  disable `enable_device_compliance_policy` in tenants without them.
- The Okta OIDC app uses `client_secret_basic`; applications that support
  `private_key_jwt` with a published JWKS should prefer it.
- Country-based named locations, risk-based CA (P2), and session controls
  (sign-in frequency, persistent browser) are documented extension points,
  not implemented, to keep the repo small.

## CV bullet

> Engineered cross-IdP federation as code in Terraform — Entra ID and Okta
> OIDC/SAML app registrations with claims mapping, phishing-resistant
> Conditional Access and Okta sign-on policies (report-only rollout,
> break-glass exclusion), and zero-downtime signing-certificate rotation
> runbooks — validated in CI with no cloud credentials.

## Licence

MIT — see [LICENSE](LICENSE). Copyright (c) 2026 Peace Adewumi.
