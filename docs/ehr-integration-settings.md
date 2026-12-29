# EHR integration settings

Environment variables for a site with an EHR integration: patient verification over Epic on FHIR,
results sent as HL7 to the site's receiving system, and code scanning. The settings below, and the
`EPIC_ON_FHIR_*` names in `.env.template`, are read when used, never at boot, so a site without an EHR
integration boots with them blank.
The code is in `app/services/ehr/settings.rb` and `app/services/api/hl7_receiver/`.

The web build has its own copies of `EHR_SITE_NAME` and `EHR_BARCODE_SCAN_FEATURE_ENABLED`, plus
`EHR_INTEGRATION_FEATURE_ENABLED` (see cias-web's `.env.example`). Set both sides to match.

## HL7 receiver

The site's interface engine that takes the results (Cloverleaf for Henry Ford).

| Setting | Value |
|---|---|
| `HL7_RECEIVER_TOKEN_URL` | Token endpoint. Required to send. |
| `HL7_RECEIVER_URL` | Endpoint that takes the HL7 messages. Required to send. |
| `HL7_RECEIVER_USERNAME`, `HL7_RECEIVER_PASSWORD` | Token request credentials. Required to send. |
| `HL7_RECEIVER_CLIENT_ID`, `HL7_RECEIVER_CLIENT_SECRET` | Token request client. Required to send. |
| `HL7_RECEIVER_SSL_VERIFY` | `false`, `0` or `off` turns certificate verification off. Anything else, blank included, verifies. |
| `HL7_RECEIVER_CA_CERT` | PEM added to the system trust store. See below. |

A blank URL or credential stops the send before anything goes out, with an error naming the setting,
reported to Sentry, and the job retries. If the token request is refused (a wrong credential), that
session's results are skipped, not retried; Sentry gets "no token issued", which names no setting.

To roll back certificate verification, set `HL7_RECEIVER_SSL_VERIFY=false` (`False` or `no` still
verify). On ECS that takes the SSM change plus a new deployment of the API and worker services.

Henry Ford's HL7 listener (`:7443`) serves its certificate without the Entrust OV intermediate, so
`HL7_RECEIVER_CA_CERT` must hold that intermediate. The Sectigo R46 root comes from the system trust
store once `ca-certificates` is current; add the root here as well only on a host that predates R46.

## HL7 message values

The site's receiving system assigns these. They have no defaults.

| Setting | HL7 field |
|---|---|
| `HL7_SENDING_FACILITY` | MSH-4 |
| `HL7_RECEIVING_FACILITY` | MSH-6 |
| `HL7_PROCESSING_ID` | MSH-11: `P` in production, `T` elsewhere |
| `HL7_DOCUMENT_TYPE` | TXA-2 |
| `HL7_OBSERVATION_VALUE_PREFIX` | OBX-5 prefix of the PDF report |
| `HL7_REPORT_TIMEZONE` | Time zone of every HL7 timestamp, e.g. `Eastern Time (US & Canada)` |

All are checked before anything is sent. The send stops, and Sentry gets the setting names (never the
values), when a value:

- is blank;
- contains `|`, `~`, a line break or a double quote;
- starts or ends with whitespace.

`^`, `&` and `\` are allowed, since composite values use them.

The timestamps carry no offset, so the receiver reads them in its own local time: set the zone the site's
receiving system uses. A name Rails doesn't know stops the send like a blank value. Use a name that follows
daylight saving time (`Eastern Time (US & Canada)`, `America/Chicago`): a fixed offset such as `EST` or
`Etc/GMT+5` stays an hour off all summer, and links such as `US/Eastern` may be missing on newer hosts.

## Site identity

| Setting | Value |
|---|---|
| `EHR_SITE_NAME` | The site's name in API messages. Blank: `EHR`. |
| `EHR_CSV_PREFIX` | Prefix of the patient-detail columns in CSV exports. Blank: `ehr_patient`. |
| `EHR_APPOINTMENTS_FROM_PAST` | `1` lets patient verification match past appointments. |

## Code scanning

Participants can scan the code printed on the site's patient labels instead of typing their details
(`verify_by_code`).

| Setting | Value |
|---|---|
| `EHR_BARCODE_SCAN_FEATURE_ENABLED` | `1` (surrounding spaces ignored) turns scanning on. Anything else, blank included, leaves it off. |
| `EHR_BARCODE_PATIENT_ID_PATTERN` | Where the patient ID sits in the scanned text and what it may contain: a regular expression with a named group `patient_id`. Required when scanning is on. |
| `EPIC_ON_FHIR_BARCODE_IDENTIFIER_SYSTEM` | FHIR identifier system (OID) of that patient ID. Required when scanning is on. |
| `EPIC_ON_FHIR_SYSTEM_IDENTIFIER` | Type label (`identifier.type.text`, exact) of the patient identifier CIAS keeps and sends in HL7, e.g. `EPI`. Used by every verification; required when scanning is on. |

With scanning on, a blank required setting refuses every scan. It is logged on every scan and reported
to Sentry once per app process (web, worker, release, console or rake task), when it starts.

Put the ID's rules in the group itself. Henry Ford's labels carry `<PtID>Z394</PtID>`, with an ID of up to
10 letters or digits, padded with spaces or tabs: `<PtID>[[:space:]]*(?<patient_id>[A-Za-z0-9]{1,10})[[:space:]]*</PtID>`. A code the pattern doesn't match is
refused as unreadable. Close the group on both sides (a tag, a separator, `\A` or `\z`): an ID that runs
into more letters, digits, `.` or `-` is refused, so the pattern can't cut a longer ID down to another one. That includes text the pattern itself
matches there: a literal prefix like `MRN` in `MRN(?<patient_id>\d+)` as much as a `.*`. Every ID must also
be 1 to 64 letters, digits, `.` or `-`, whatever the pattern allows.

Every scan fails, with an error naming the setting (reported to Sentry), when the pattern:

- isn't a valid regular expression;
- starts or ends with whitespace;
- has no `patient_id` group.

In a local `.env`, single-quote a pattern with backslashes (`EHR_BARCODE_PATIENT_ID_PATTERN='\A(?<patient_id>\d+)\z'`).
dotenv drops backslashes from unquoted and double-quoted values.

## Trying it locally

The seeds create no EHR data. Verification always asks Epic, so to walk through the EHR screen, point the
`EPIC_ON_FHIR_*` settings at a non-production Epic and use one of its test patients with an upcoming
appointment. The intervention needs EHR access and a clinic location (add one with
`rails clinic_locations:add`) whose department and external name match that appointment's location.

To try the HL7 message or the CSV without Epic, create a patient record with made-up values in the console
and link it to the participant:
`user.update!(hfhs_patient_detail: HfhsPatientDetail.create!(patient_id: 'TEST1', first_name: 'Test', last_name: 'Patient'))`.

## Upgrading from the Henry Ford names

This release reads only the new names; the old ones are no longer a fallback. On an existing site, set
every new name before deploying cias-api (cias-api deploys before cias-web).

| Old name or built-in value | New setting | Henry Ford's value |
|---|---|---|
| `HFHS_URL`, `HFHS_TOKEN_URL`, `HFHS_USERNAME`, `HFHS_PASSWORD`, `HFHS_CLIENT_ID`, `HFHS_CLIENT_SECRET`, `HFHS_CA_CERT` | `HL7_RECEIVER_*`, same suffix | unchanged |
| `HFHS_SSL_VERIFY` | `HL7_RECEIVER_SSL_VERIFY` | write out `true` or `false`: blank now verifies |
| `PROCESSING` | `HL7_PROCESSING_ID` | unchanged |
| `HFH_REPORT_TIMEZONE` | `HL7_REPORT_TIMEZONE` | unchanged; no longer falls back to the participant's zone |
| `HFHS_APPOINTMENTS_FROM_PAST` | `EHR_APPOINTMENTS_FROM_PAST` | unchanged |
| built in: MSH-4 `HFHS` | `HL7_SENDING_FACILITY` | `HFHS` |
| built in: MSH-6 `HFH` | `HL7_RECEIVING_FACILITY` | `HFH` |
| built in: TXA-2 `DASST-D` | `HL7_DOCUMENT_TYPE` | `DASST-D` |
| built in: OBX-5 `EpicWBS^PDF^Base64` | `HL7_OBSERVATION_VALUE_PREFIX` | `EpicWBS^PDF^Base64` |
| built in: CSV prefix `henry_ford_health` | `EHR_CSV_PREFIX` | `henry_ford_health` |
| built in: "Henry Ford" in messages | `EHR_SITE_NAME`, in cias-api and the web build | `Henry Ford` |
| web `HFHS_INTEGRATION_FEATURE_ENABLED` | web `EHR_INTEGRATION_FEATURE_ENABLED` | unchanged; needs a web rebuild |

A blank HL7 value stops each send before anything goes out, with an error naming the setting, and the job
retries. `EHR_CSV_PREFIX` and `EHR_SITE_NAME` give no error: a missed one quietly changes the CSV columns
or the message text.
