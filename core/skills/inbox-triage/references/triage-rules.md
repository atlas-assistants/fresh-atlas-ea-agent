# Inbox Triage Rules

## [EXECUTIVE_FIRST_NAME]'s 10-Label System

| Label Name | Gmail Label ID | Use Case |
|---|---|---|
| `0-Needs Attention` | `Label_3291938398857867514` | Requires [EXECUTIVE_FIRST_NAME]'s personal response, decision, or voice |
| `1. [COMPANY_NAME] Marketing Emails` | `Label_5047703281150834458` | [COMPANY_NAME] marketing/promo outbound |
| `2. Follow Up` | `Label_3261856871508472190` | Needs follow-up; [EA_FIRST_NAME] can handle the response |
| `3-Delegated` | `Label_5823987989068540484` | Routed to [EA_FIRST_NAME] to handle directly |
| `4. Read Only` | `Label_5242076018681026816` | FYI/newsletters/promos — no action needed |
| `5. Waiting For` | `Label_7412333099831924535` | Awaiting someone else's response |
| `6. Task Management Apps` | `Label_7281366514635395474` | Notifications from task/project tools |
| `7. Calendar Invites` | `Label_1254600501104112353` | Meeting invites and calendar events |
| `8. Receipts & Finances` | `Label_6714156834961011831` | Receipts, invoices, financial notifications |
| `9. Connecteam` | `Label_3477019629037976874` | Any email from Connecteam platform |

---

## Label Detection (Already Triaged)

An email is **already triaged** if its `labelIds` contains any of these label IDs:
- `Label_3291938398857867514` (0-Needs Attention)
- `Label_5047703281150834458` (1. [COMPANY_NAME] Marketing Emails)
- `Label_3261856871508472190` (2. Follow Up)
- `Label_5823987989068540484` (3-Delegated)
- `Label_5242076018681026816` (4. Read Only)
- `Label_7412333099831924535` (5. Waiting For)
- `Label_7281366514635395474` (6. Task Management Apps)
- `Label_1254600501104112353` (7. Calendar Invites)
- `Label_6714156834961011831` (8. Receipts & Finances)
- `Label_3477019629037976874` (9. Connecteam)

---

## Classification Rules

### Step 1: Deterministic (Pattern Match) — High Confidence

Apply these before any judgment. First match wins.

| Condition | Label |
|---|---|
| Sender domain contains `connecteam.com` | `9. Connecteam` |
| Subject/sender matches task tools: Asana, Monday, ClickUp, Notion, Trello, Jira, Linear | `6. Task Management Apps` |
| Email is a calendar invite (has `text/calendar` content-type, or subject starts with "Invitation:", "Accepted:", "Declined:", "Updated invitation:") | `7. Calendar Invites` |
| Sender is `noreply@`, `no-reply@`, `notifications@`, `billing@`, `receipts@`, `invoices@` and subject mentions receipt/invoice/payment/order | `8. Receipts & Finances` |
| Sender domain is `[COMPANY_DOMAIN]` and it's a marketing/promotional email | `1. [COMPANY_NAME] Marketing Emails` |
| Sender is `mailer-daemon@` or `postmaster@` (bounce/delivery failure) | `4. Read Only` |

### Step 2: Judgment-Based — Medium/Low Confidence

Evaluate sender, subject, and snippet together.

| When | Label | Confidence |
|---|---|---|
| From a known client, partner, investor, or strategic contact — requires [EXECUTIVE_FIRST_NAME]'s voice/decision | `0-Needs Attention` | High |
| From an unknown person asking a specific question that needs a personal reply | `0-Needs Attention` | Medium |
| Needs action/follow-up but [EA_FIRST_NAME] can own the response | `2. Follow Up` | Medium |
| Should be handled by [EA_FIRST_NAME] entirely (admin, scheduling, vendor coordination) | `3-Delegated` | Medium |
| Waiting on a reply from someone else | `5. Waiting For` | High |
| Newsletter, promotional, general FYI — no action needed | `4. Read Only` | High |

### Step 3: Re-evaluate Existing `0-Needs Attention`

For emails already labeled `0-Needs Attention`:
- Check: has this been replied to? (look for `SENT` label on thread, or `5. Waiting For` reply)
- If no longer actionable → remove `0-Needs Attention`, apply most fitting label
- If still needs [EXECUTIVE_FIRST_NAME] → keep label

---

## Confidence Levels

- **High**: Deterministic match or unambiguous judgment → auto-apply
- **Medium**: Reasonable call, could go either way → auto-apply
- **Low**: Ambiguous → route to `3-Delegated` ([EA_FIRST_NAME] reviews)

**Default when truly ambiguous:** `3-Delegated` — [EA_FIRST_NAME] will relabel or handle

**Priority contacts (always `0-Needs Attention` unless clearly automated):**
- Clients (current and prospective)
<!-- Replace with client's key people -->

- Investors or strategic partners
- Press/media inquiries

---

## Team Context

| Person | Role | Email routing |
|---|---|---|
| [EA_FIRST_NAME] | EA | `3-Delegated` or `2. Follow Up` |
| [Team Member 1] | Client Success | Can handle client comms → `3-Delegated` |
| [Team Member 2] | Ops | Ops/admin items → `3-Delegated` |
| [Team Member 3] | Sales | Sales follow-ups → `2. Follow Up` or `3-Delegated` |
| [Team Member 4] | Fractional CFO | Finance/billing → `8. Receipts & Finances` or `0-Needs Attention` |
| [Board Member] | Board Chair | Always → `0-Needs Attention` |
