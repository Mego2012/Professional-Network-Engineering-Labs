# Module 17 — REST APIs for Network Automation

**Scope:** Exam — ENCOR 350-401 v1.2 (Automation domain: REST API response codes and payloads; Catalyst Center and SD-WAN Manager APIs; Security domain: REST API security)

## Learning Objectives

- Explain REST architectural constraints and how HTTP methods map to CRUD operations.
- Interpret HTTP status codes and JSON response payloads returned by network APIs.
- Use request headers correctly (`Content-Type`, `Accept`, `Authorization`, `X-Auth-Token`).
- Compare API authentication methods: Basic, token, API key, OAuth 2.0, session cookie + CSRF token.
- Call device APIs (RESTCONF on IOS-XE) and controller APIs (Catalyst Center, SD-WAN Manager) from Python `requests` with timeouts and TLS verification.
- Handle pagination, rate limiting (HTTP 429), errors and idempotency.
- Apply REST API security practices.

## Exam Mapping

| ENCOR v1.2 area | Topic | Where |
|---|---|---|
| Automation | Interpret REST API response codes and results in payload | [Status codes](#http-status-codes) |
| Automation | Describe the APIs for Catalyst Center (DNA Center) and SD-WAN Manager (vManage) | [Controller APIs](#controller-apis) |
| Automation | Construct valid JSON | [Payloads](#json-payloads) |
| Security | REST API security | [API security](#rest-api-security) |

Objective numbers changed in v1.2; check the official
[ENCOR exam topics](https://learningnetwork.cisco.com/s/encor-exam-topics). NETCONF and
RESTCONF in depth: [Module 18](../18-netconf-and-restconf/README.md); YANG: [Module 19](../19-yang-models/README.md).

## Key Concepts

### REST in one page

REST (Representational State Transfer) is an architectural style over HTTP:

- **Client–server** and **stateless** — each request carries everything needed (credentials/token, parameters).
- **Resources** identified by URIs (`/dna/intent/api/v1/network-device/{id}`); **representations** (JSON, XML) are exchanged.
- **Uniform interface** — standard methods, status codes and media types.
- **Cacheable** responses, **layered** system (proxies, load balancers).

```text
https://sandbox.example.net:443/dna/intent/api/v1/network-device?family=Switches&offset=1&limit=50
└scheme┘ └──────host──────────┘└port┘└──────────── path (resource) ─────┘└──── query parameters ────┘
```

### HTTP methods and CRUD

| CRUD | Method | Idempotent | Safe | Typical response |
|---|---|---|---|---|
| Create | **POST** | No | No | 201 Created (+ `Location`), or 202 Accepted for async tasks |
| Read | **GET** | Yes | Yes | 200 OK with body |
| Update (replace) | **PUT** | Yes | No | 200/204 (201 if it created the resource) |
| Update (merge) | **PATCH** | Not guaranteed (RESTCONF merge is effectively idempotent) | No | 200/204 |
| Delete | **DELETE** | Yes | No | 204 No Content |
| Metadata | HEAD / OPTIONS | Yes | Yes | Headers only / allowed methods |

### HTTP status codes

| Code | Meaning | Network-API example |
|---|---|---|
| **200 OK** | Success with body | GET interface list |
| **201 Created** | Resource created | RESTCONF PUT/POST created Loopback100 |
| **202 Accepted** | Accepted, processing asynchronously | Catalyst Center returns a `taskId` to poll |
| **204 No Content** | Success, no body | RESTCONF PATCH/DELETE |
| 301/302/307 | Redirect | HTTP → HTTPS |
| **400 Bad Request** | Malformed request/payload | Invalid JSON, wrong YANG leaf |
| **401 Unauthorized** | Missing/invalid authentication | Expired token |
| **403 Forbidden** | Authenticated but not permitted | Read-only role attempting POST |
| **404 Not Found** | Resource does not exist | GET Loopback999 |
| 405 Method Not Allowed | Method not supported on that URI | POST on a read-only resource |
| 406 Not Acceptable | Server cannot produce the `Accept` type | `Accept: application/json` on RESTCONF instead of `application/yang-data+json` |
| **409 Conflict** | State conflict | RESTCONF POST of an existing resource ("data-exists") |
| 415 Unsupported Media Type | Wrong `Content-Type` | Sending `application/json` to RESTCONF |
| **429 Too Many Requests** | Rate limited | Catalyst Center API rate limit; honour `Retry-After` |
| **500** / 502 / 503 / 504 | Server-side failure / gateway / unavailable / timeout | Controller overloaded or upgrading |

Rule of thumb: **2xx** success, **3xx** redirect, **4xx** client mistake (fix your request),
**5xx** server problem (retry with back-off).

### Headers

| Header | Purpose | Example |
|---|---|---|
| `Content-Type` | Format of the request body | `application/json`, `application/yang-data+json` |
| `Accept` | Format the client wants back | `application/yang-data+json` |
| `Authorization` | Credentials | `Basic bmV0YWRtaW46...`, `Bearer eyJ...` |
| `X-Auth-Token` | Catalyst Center token header | token from `/dna/system/api/v1/auth/token` |
| `X-XSRF-TOKEN` | SD-WAN Manager CSRF protection for POST/PUT/DELETE | token from `/dataservice/client/token` |
| `Retry-After` | Seconds to wait after 429/503 | `30` |

### Authentication methods

| Method | How it works | Notes |
|---|---|---|
| HTTP Basic | `Authorization: Basic base64(user:password)` on every request | Only over HTTPS; base64 is encoding, not encryption. RESTCONF on IOS-XE uses it. |
| Token | Exchange credentials once for a token, send the token on later calls | Catalyst Center: POST with Basic → `{"Token": "..."}` valid ~1 h |
| API key | Static key in a header | Easy, but long-lived — rotate and scope it (Meraki `Authorization: Bearer <key>`) |
| OAuth 2.0 | Authorization server issues scoped, expiring access tokens | Cloud APIs, client-credentials flow for automation |
| Session cookie + CSRF | Form login sets `JSESSIONID`; CSRF token required for writes | SD-WAN Manager |

### JSON payloads

```json
{
  "response": [
    {
      "hostname": "edge-sw-01.lab.example.com",
      "managementIpAddress": "10.0.99.21",
      "platformId": "C9300-24P",
      "softwareVersion": "17.9.4",
      "reachabilityStatus": "Reachable",
      "upTime": "12 days, 3:22:10.00",
      "id": "6a7c...-device-uuid"
    }
  ],
  "version": "1.0"
}
```

Reading payloads: `data["response"][0]["hostname"]`. Controller APIs usually wrap results
in a top-level key (`response`, `data`); RESTCONF uses the YANG module-qualified name
(`"ietf-interfaces:interfaces"`).

### Controller APIs

```mermaid
sequenceDiagram
    participant S as Script
    participant CC as Catalyst Center
    S->>CC: POST /dna/system/api/v1/auth/token (Basic auth)
    CC-->>S: 200 {"Token": "eyJ..."}
    S->>CC: GET /dna/intent/api/v1/network-device?offset=1&limit=500 (X-Auth-Token)
    CC-->>S: 200 {"response": [...]}
    S->>CC: POST /dna/intent/api/v1/network-device-poller/cli/read-request (command runner)
    CC-->>S: 202 {"response": {"taskId": "..."}}
    S->>CC: GET /dna/intent/api/v1/task/{taskId}
    CC-->>S: 200 {"response": {"progress": "{\"fileId\":\"...\"}"}}
```

| Platform | API families | Auth | Example endpoints |
|---|---|---|---|
| **Catalyst Center** (DNA Center) | **Intent API** (northbound REST), Integration API (ITSM/IPAM), Multivendor SDK (southbound), Events/Webhooks (outbound) | Token (`X-Auth-Token`) | `/dna/intent/api/v1/network-device`, `/site`, `/client-health`, `/task/{id}` |
| **SD-WAN Manager** (vManage) | REST under `/dataservice` for monitoring, configuration, device actions, real-time and bulk statistics | `j_security_check` session + `X-XSRF-TOKEN` | `/dataservice/device`, `/dataservice/device/bfd/sessions?deviceId=`, `/dataservice/template/device` |
| **IOS-XE device** | RESTCONF (YANG-modelled), plus NETCONF and gNMI | Basic over HTTPS | `/restconf/data/ietf-interfaces:interfaces` |
| **Meraki** | Dashboard API v1 | API key | `/api/v1/organizations/{orgId}/devices` |

Both controllers are reachable for practice through Cisco DevNet always-on/reservable
sandboxes; the lab script for Catalyst Center reads the URL and credentials from
environment variables so it can be pointed at any sandbox.

### Pagination, rate limits, async tasks

- **Pagination**: `offset`/`limit` (Catalyst Center starts offset at 1), cursor/`Link` headers (Meraki), `startingAfter`. Loop until a page returns fewer than `limit` items.
- **Rate limits**: on HTTP 429 wait `Retry-After` seconds, then retry with exponential back-off.
- **Async**: 202 + `taskId` → poll `/task/{id}` until `endTime`/`isError` is present.

### REST API security

| Practice | Why |
|---|---|
| HTTPS only, **validate certificates** (`verify=True` or a CA bundle) | Disabling verification exposes tokens/credentials to MITM |
| Least-privilege API accounts / RBAC roles | A leaked read-only token cannot change the network |
| Short-lived tokens, rotate keys, never hard-code secrets | Limit blast radius; keep secrets in env vars/vaults |
| Input validation and payload size limits on the server | Prevent injection/DoS |
| Rate limiting and audit logging | Detect abuse; correlate changes to accounts |
| Restrict API access by source (ACL on `ip http`, management VRF) | Shrink the attack surface |

## Configuration Reference

### Enable RESTCONF on IOS-XE

```text
username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
ip http secure-server
ip http authentication local
ip http secure-trustpoint TP-self-signed-xxxxxxxx    ! auto-created; or enrol a CA-signed cert
no ip http server                                     ! no plain HTTP
restconf
ip http access-class ipv4 API-CLIENTS                 ! restrict who can reach the API
ip access-list standard API-CLIENTS
 permit 10.0.99.0 0.0.0.255
```

### curl equivalents

```bash
# Read interfaces (RESTCONF); -u prompts for the password when only the user is given
curl --cacert r1-ca.pem -u netadmin \
  -H "Accept: application/yang-data+json" \
  https://10.0.99.11/restconf/data/ietf-interfaces:interfaces

# Catalyst Center token (sandbox URL from your reservation)
curl --cacert cc-ca.pem -u "$CC_USER" -X POST "$CC_URL/dna/system/api/v1/auth/token"
```

### Python `requests` pattern

```python
import os
import requests

session = requests.Session()
session.auth = (os.environ["LAB_API_USER"], os.environ["LAB_API_PASSWORD"])
session.headers.update({"Accept": "application/yang-data+json"})
session.verify = os.environ.get("LAB_CA_BUNDLE", True)   # path to CA file, or True for system CAs

resp = session.get("https://10.0.99.11/restconf/data/ietf-interfaces:interfaces", timeout=(5, 30))
resp.raise_for_status()
for intf in resp.json()["ietf-interfaces:interfaces"]["interface"]:
    print(intf["name"], intf.get("enabled"))
```

`timeout=(5, 30)` = 5 s to connect, 30 s to read. Without a timeout, `requests` can wait forever.

## Verification Commands

| Command | Purpose |
|---|---|
| `show running-config \| include restconf\|ip http` | RESTCONF and HTTPS server enabled |
| `show platform software yang-management process` | `nginx`, `confd`, `pubd` etc. running |
| `show ip http server secure status` | HTTPS server state, trustpoint, ciphers |
| `show ip http server session-module` | RESTCONF session module active |
| `curl -v ...` | Full request/response headers and TLS handshake |
| `python3 script.py --verbose` | Lab scripts print method, URL and status for every call |

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `401 Unauthorized` | Wrong credentials, user lacks privilege 15, or `ip http authentication local` missing |
| `406 Not Acceptable` / `415 Unsupported Media Type` | Use `application/yang-data+json` for RESTCONF `Accept`/`Content-Type` |
| `404` on a valid-looking URI | Wrong module prefix (`ietf-interfaces:interfaces`), list key not URL-encoded (`GigabitEthernet1%2F0%2F1`) |
| `409 Conflict` on POST | Resource exists; use PUT/PATCH |
| `SSLError: CERTIFICATE_VERIFY_FAILED` | Device uses a self-signed cert: export it and pass it as CA bundle, or enrol a CA-signed certificate. Disabling verification is a lab-only last resort |
| `429 Too Many Requests` | Back off, honour `Retry-After`, paginate with larger pages |
| Script hangs | No `timeout=` on the request |

## Knowledge Check

**Q1.** A RESTCONF PATCH returns `204`. What does that mean?

<details><summary>Answer</summary>

Success with no response body — the change was applied.

</details>

**Q2.** What is the difference between 401 and 403?

<details><summary>Answer</summary>

401: the request is not authenticated (missing/invalid credentials or token). 403: the client is authenticated but not authorised for that action/resource.

</details>

**Q3.** Which HTTP method is not idempotent and is typically used to create resources?

<details><summary>Answer</summary>

POST.

</details>

**Q4.** How does a script authenticate to the Catalyst Center Intent API?

<details><summary>Answer</summary>

It sends a POST with HTTP Basic credentials to `/dna/system/api/v1/auth/token`, receives a token in the JSON body, and includes it as the `X-Auth-Token` header on subsequent requests.

</details>

**Q5.** A Catalyst Center API returns `202` with a `taskId`. What should the client do?

<details><summary>Answer</summary>

Poll `/dna/intent/api/v1/task/{taskId}` until the task finishes (end time present / `isError` false) and then read the result.

</details>

**Q6.** Given `{"response": [{"hostname": "sw1", "reachabilityStatus": "Unreachable"}]}`, write the Python expression for the status.

<details><summary>Answer</summary>

`data["response"][0]["reachabilityStatus"]` → `"Unreachable"`.

</details>

**Q7.** What extra header does SD-WAN Manager require for POST/PUT/DELETE after login?

<details><summary>Answer</summary>

`X-XSRF-TOKEN`, obtained from `/dataservice/client/token`, alongside the `JSESSIONID` session cookie.

</details>

**Q8.** Why should `verify=False` not be used in production scripts?

<details><summary>Answer</summary>

It disables TLS certificate validation, so the script would send credentials or tokens to any server impersonating the device/controller (man-in-the-middle).

</details>

**Q9.** Which status code indicates rate limiting, and which header tells the client when to retry?

<details><summary>Answer</summary>

429 Too Many Requests, with `Retry-After`.

</details>

**Q10.** Which media type does RESTCONF use for JSON?

<details><summary>Answer</summary>

`application/yang-data+json` (RFC 8040).

</details>

## Labs

| Lab | Description |
|---|---|
| [encor-lab-17-01-restconf-requests-json](labs/encor-lab-17-01-restconf-requests-json/README.md) | Python `requests` against IOS-XE RESTCONF: read and parse interface data and statistics, create/modify/delete a loopback with correct status-code handling, plus an optional Catalyst Center sandbox inventory script with token auth and pagination. |
| [encor-lab-17-02-controller-api-codes-mock](labs/encor-lab-17-02-controller-api-codes-mock/README.md) | Fundamentals: a local mock of Catalyst Center and SD-WAN Manager APIs; authenticate and interpret 200/201/202/204/400/401/403/404/409/429/5xx responses, async tasks and CSRF tokens. |
| [encor-lab-17-03-catalyst-center-sdwan-api-client](labs/encor-lab-17-03-catalyst-center-sdwan-api-client/README.md) | Advanced: a reusable Catalyst Center + SD-WAN Manager client (token renewal, retries with Retry-After, pagination, task polling, CSRF) and a schema-validated reconciliation report, with tests. |

## References

- RFC 9110 — HTTP Semantics — <https://www.rfc-editor.org/rfc/rfc9110>
- RFC 8040 — RESTCONF Protocol — <https://www.rfc-editor.org/rfc/rfc8040>
- Catalyst Center API documentation — <https://developer.cisco.com/docs/dna-center/>
- Catalyst SD-WAN Manager API documentation — <https://developer.cisco.com/docs/sdwan/>
- Python Requests documentation — <https://requests.readthedocs.io/>

## ملخص بالعربية

الـ **REST** أسلوب لبناء واجهات برمجية فوق HTTP: كل مورد له URI، والطلبات بلا حالة (stateless)، وتتبادل تمثيلات بصيغة JSON أو XML.
الطرق: **GET** للقراءة، **POST** للإنشاء، **PUT** للاستبدال، **PATCH** للدمج، **DELETE** للحذف.
رموز الحالة مهمة في الامتحان: 2xx نجاح (200 و 201 و 202 و 204)، و 4xx خطأ من العميل (400 و 401 و 403 و 404 و 409 و 415 و 429)، و 5xx خطأ في الخادم.

المصادقة قد تكون **Basic** (كما في RESTCONF)، أو **Token** كما في **Catalyst Center** حيث يُرسَل الرمز في ترويسة `X-Auth-Token`،
أو جلسة مع `X-XSRF-TOKEN` كما في **SD-WAN Manager**، أو API key أو OAuth 2.0.
في Python نستخدم مكتبة **requests** مع `timeout` دائماً، ومع التحقق من الشهادة (`verify`) وعدم تعطيله إلا في مختبر معزول مع تحذير واضح،
ونقرأ كلمات المرور من متغيرات البيئة. نتعامل مع الصفحات (pagination) وحدود المعدل (429 و Retry-After) والمهام غير المتزامنة (202 و taskId).
