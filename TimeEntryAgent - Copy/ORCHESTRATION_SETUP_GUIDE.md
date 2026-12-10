+# Orchestration Setup Guide - Time Entry Assistant
+
+Tämä ohje auttaa sinua luomaan tarvittavat Orchestrationit Time Entry Assistant -agentille. Jokainen Orchestration toimii Agent Actionina, jota agentin skillit voivat kutsua.
+
+## Yleiskatsaus
+
+Time Entry Assistant tarvitsee seuraavat Orchestrationit:
+
+| Orchestration | Toiminto | Skill joka käyttää |
+|---------------|----------|-------------------|
+| `readCalendarEvents` | Lukee kalenteritapahtumat | calendar-reader |
+| `readJiraIssues` | Hakee Jira-issuet | jira-issue-tracker |
+| `readJiraWorklogs` | Hakee Jira worklogit | jira-issue-tracker |
+| `readEfecteTickets` | Hakee Efecte-tiketit | efecte-ticket-tracker |
+| `readEfecteTimeLogs` | Hakee Efecte-aikalokit | efecte-ticket-tracker |
+
+## Ennen Aloittamista
+
+### Tarvitset:
+1. **Workday App Builder** -pääsyn (developer.workday.com)
+2. **API-tunnukset** palveluihin joita haluat integroida:
+   - Microsoft 365 / Google Calendar (kalenterille)
+   - Jira Cloud (API token + domain)
+   - Efecte (API key + instance URL)
+
+### Vaiheet (kaikille Orchestrationeille):
+1. Kirjaudu **developer.workday.com**
+2. Mene **App Builder** → Valitse sovelluksesi **Time Entry Assistant v2**
+3. Valitse **Orchestration Builder**
+4. Luo uusi Orchestration
+
+---
+
+## 1. Kalenteri-Orchestration: `readCalendarEvents`
+
+### A) Luo Orchestration
+
+**Orchestration Builder:**
+1. **New Orchestration** → Nimeä: `readCalendarEvents`
+2. **Description:** "Reads calendar events for time entry suggestions"
+
+### B) Konfiguroi Input-parametrit
+
+```json
+{
+  "startDate": {
+    "type": "string",
+    "format": "date",
+    "description": "Start date (YYYY-MM-DD)",
+    "required": true
+  },
+  "endDate": {
+    "type": "string",
+    "format": "date",
+    "description": "End date (YYYY-MM-DD)",
+    "required": true
+  },
+  "includeTypes": {
+    "type": "array",
+    "items": {
+      "type": "string",
+      "enum": ["meeting", "appointment", "blocked"]
+    },
+    "description": "Event types to include",
+    "required": false
+  }
+}
+```
+
+### C) Lisää HTTP Call
+
+#### Microsoft 365 Calendar:
+
+**Endpoint:** `https://graph.microsoft.com/v1.0/me/calendarview`
+
+**Method:** GET
+
+**Query Parameters:**
+```
+startDateTime={startDate}T00:00:00Z
+endDateTime={endDate}T23:59:59Z
+$select=subject,start,end,location,attendees,categories
+$orderby=start/dateTime
+```
+
+**Headers:**
+```
+Authorization: Bearer {access_token}
+Content-Type: application/json
+```
+
+**OAuth Setup:**
+1. Luo Azure AD App Registration
+2. Lisää **Calendars.Read** permission
+3. Konfiguroi OAuth2 Orchestration Builderissa
+
+#### Google Calendar:
+
+**Endpoint:** `https://www.googleapis.com/calendar/v3/calendars/primary/events`
+
+**Method:** GET
+
+**Query Parameters:**
+```
+timeMin={startDate}T00:00:00Z
+timeMax={endDate}T23:59:59Z
+singleEvents=true
+orderBy=startTime
+```
+
+**Headers:**
+```
+Authorization: Bearer {access_token}
+Content-Type: application/json
+```
+
+### D) Transform Response
+
+**Output Format:**
+```json
+{
+  "events": [
+    {
+      "id": "event-id-123",
+      "title": "Sprint Planning",
+      "startTime": "2026-12-01T09:00:00Z",
+      "endTime": "2026-12-01T10:00:00Z",
+      "duration": 1.0,
+      "type": "meeting",
+      "attendees": ["user1@company.com", "user2@company.com"],
+      "location": "Conference Room A",
+      "isWorkRelated": true
+    }
+  ],
+  "totalEvents": 15,
+  "totalHours": 12.5
+}
+```
+
+**Transformation Script (Orchestration Builder):**
+```javascript
+// Transform Microsoft Graph response
+const events = response.value.map(event => {
+  const start = new Date(event.start.dateTime);
+  const end = new Date(event.end.dateTime);
+  const duration = (end - start) / (1000 * 60 * 60); // hours
+  
+  return {
+    id: event.id,
+    title: event.subject,
+    startTime: event.start.dateTime,
+    endTime: event.end.dateTime,
+    duration: duration,
+    type: determineEventType(event),
+    attendees: event.attendees.map(a => a.emailAddress.address),
+    location: event.location?.displayName || "",
+    isWorkRelated: isWorkRelated(event)
+  };
+});
+
+function determineEventType(event) {
+  // Meeting: has attendees
+  if (event.attendees && event.attendees.length > 1) return "meeting";
+  
+  // Blocked: specific categories or keywords
+  if (event.categories?.includes("Focus Time")) return "blocked";
+  if (event.subject?.toLowerCase().includes("focus")) return "blocked";
+  
+  return "appointment";
+}
+
+function isWorkRelated(event) {
+  // Skip personal events
+  const personalKeywords = ["lunch", "dentist", "doctor", "personal"];
+  const subject = event.subject?.toLowerCase() || "";
+  
+  return !personalKeywords.some(kw => subject.includes(kw));
+}
+
+return {
+  events: events.filter(e => e.isWorkRelated),
+  totalEvents: events.length,
+  totalHours: events.reduce((sum, e) => sum + e.duration, 0)
+};
+```
+
+### E) Rekisteröi Agent Actioniksi
+
+**Orchestration Builder:**
+1. **Enable as Agent Action** ✅
+2. **Action Name:** `read_calendar_events`
+3. **Description:** "Read calendar events for time entry suggestions"
+4. **Input Schema:** Käytä Step B:n schemaa
+5. **Save & Deploy**
+
+---
+
+## 2. Jira Orchestration #1: `readJiraIssues`
+
+### A) Luo Orchestration
+
+1. **New Orchestration** → Nimeä: `readJiraIssues`
+2. **Description:** "Fetches Jira issues assigned to the user"
+
+### B) Input-parametrit
+
+```json
+{
+  "startDate": {
+    "type": "string",
+    "format": "date",
+    "required": true
+  },
+  "endDate": {
+    "type": "string",
+    "format": "date",
+    "required": true
+  },
+  "assignee": {
+    "type": "string",
+    "description": "Assignee email or 'currentUser'",
+    "required": false,
+    "default": "currentUser"
+  },
+  "includeWorklogs": {
+    "type": "boolean",
+    "default": true,
+    "required": false
+  }
+}
+```
+
+### C) HTTP Call - Jira REST API
+
+**Endpoint:** `https://{your-domain}.atlassian.net/rest/api/3/search`
+
+**Method:** POST
+
+**Headers:**
+```
+Authorization: Basic {base64(email:api_token)}
+Content-Type: application/json
+```
+
+**Request Body:**
+```json
+{
+  "jql": "assignee = currentUser() AND updated >= '{startDate}' AND updated <= '{endDate}'",
+  "fields": [
+    "summary",
+    "status",
+    "project",
+    "assignee",
+    "worklog",
+    "timetracking"
+  ],
+  "maxResults": 100
+}
+```
+
+**Jira API Token:**
+1. Mene https://id.atlassian.com/manage-profile/security/api-tokens
+2. **Create API token**
+3. Tallenna token (näkyy vain kerran!)
+4. Base64-enkoodaa: `echo -n "email@domain.com:your-api-token" | base64`
+
+### D) Transform Response
+
+**Output Format:**
+```json
+{
+  "issues": [
+    {
+      "key": "DBEDEV-4229",
+      "summary": "Implement REST API authentication",
+      "project": {
+        "key": "DBEDEV",
+        "name": "Digia Business Engine Development"
+      },
+      "status": "In Progress",
+      "assignee": "matti.meikalainen@digia.com",
+      "worklogs": [
+        {
+          "date": "2026-12-01",
+          "timeSpent": 3.5,
+          "comment": "API authentication implementation",
+          "author": "matti.meikalainen"
+        }
+      ],
+      "totalTimeSpent": 5.5
+    }
+  ],
+  "totalHours": 9.5
+}
+```
+
+**Transformation Script:**
+```javascript
+const issues = response.issues.map(issue => {
+  const worklogs = issue.fields.worklog?.worklogs || [];
+  
+  // Filter worklogs by date range
+  const relevantWorklogs = worklogs
+    .filter(wl => {
+      const wlDate = new Date(wl.started);
+      return wlDate >= new Date(input.startDate) && 
+             wlDate <= new Date(input.endDate);
+    })
+    .map(wl => ({
+      date: wl.started.split('T')[0],
+      timeSpent: wl.timeSpentSeconds / 3600, // Convert to hours
+      comment: wl.comment || "",
+      author: wl.author.displayName
+    }));
+  
+  const totalTimeSpent = relevantWorklogs.reduce((sum, wl) => sum + wl.timeSpent, 0);
+  
+  return {
+    key: issue.key,
+    summary: issue.fields.summary,
+    project: {
+      key: issue.fields.project.key,
+      name: issue.fields.project.name
+    },
+    status: issue.fields.status.name,
+    assignee: issue.fields.assignee?.emailAddress || "",
+    worklogs: relevantWorklogs,
+    totalTimeSpent: totalTimeSpent
+  };
+});
+
+const totalHours = issues.reduce((sum, issue) => sum + issue.totalTimeSpent, 0);
+
+return {
+  issues: issues.filter(i => i.totalTimeSpent > 0),
+  totalHours: totalHours
+};
+```
+
+### E) Rekisteröi Agent Actioniksi
+
+1. **Enable as Agent Action** ✅
+2. **Action Name:** `read_jira_issues`
+3. **Save & Deploy**
+
+---
+
+## 3. Jira Orchestration #2: `readJiraWorklogs`
+
+Tämä on yksinkertaisempi versio joka hakee VAIN worklogit ilman issue-detaljeja.
+
+### A) Luo Orchestration
+
+1. **New Orchestration** → Nimeä: `readJiraWorklogs`
+2. **Description:** "Fetches Jira worklogs for a specific issue"
+
+### B) Input-parametrit
+
+```json
+{
+  "issueKey": {
+    "type": "string",
+    "description": "Jira issue key (e.g., DBEDEV-4229)",
+    "required": true
+  },
+  "startDate": {
+    "type": "string",
+    "format": "date",
+    "required": false
+  },
+  "endDate": {
+    "type": "string",
+    "format": "date",
+    "required": false
+  }
+}
+```
+
+### C) HTTP Call
+
+**Endpoint:** `https://{your-domain}.atlassian.net/rest/api/3/issue/{issueKey}/worklog`
+
+**Method:** GET
+
+**Headers:** (samat kuin readJiraIssues)
+
+### D) Transform Response
+
+```javascript
+const worklogs = response.worklogs
+  .filter(wl => {
+    if (!input.startDate) return true;
+    const wlDate = new Date(wl.started);
+    return wlDate >= new Date(input.startDate) && 
+           wlDate <= new Date(input.endDate);
+  })
+  .map(wl => ({
+    date: wl.started.split('T')[0],
+    timeSpent: wl.timeSpentSeconds / 3600,
+    comment: wl.comment || "",
+    author: wl.author.displayName
+  }));
+
+return {
+  issueKey: input.issueKey,
+  worklogs: worklogs,
+  totalHours: worklogs.reduce((sum, wl) => sum + wl.timeSpent, 0)
+};
+```
+
+### E) Rekisteröi Agent Actioniksi
+
+1. **Enable as Agent Action** ✅
+2. **Action Name:** `read_jira_worklogs`
+3. **Save & Deploy**
+
+---
+
+## 4. Efecte Orchestration #1: `readEfecteTickets`
+
+### A) Luo Orchestration
+
+1. **New Orchestration** → Nimeä: `readEfecteTickets`
+2. **Description:** "Fetches Efecte tickets assigned to the user"
+
+### B) Input-parametrit
+
+```json
+{
+  "startDate": {
+    "type": "string",
+    "format": "date",
+    "required": true
+  },
+  "endDate": {
+    "type": "string",
+    "format": "date",
+    "required": true
+  },
+  "assignee": {
+    "type": "string",
+    "description": "Assignee email or 'currentUser'",
+    "default": "currentUser",
+    "required": false
+  },
+  "status": {
+    "type": "array",
+    "items": {
+      "type": "string"
+    },
+    "description": "Ticket statuses to include",
+    "default": ["Open", "In Progress", "Resolved", "Closed"],
+    "required": false
+  },
+  "includeTimeLogs": {
+    "type": "boolean",
+    "default": true,
+    "required": false
+  }
+}
+```
+
+### C) HTTP Call - Efecte REST API
+
+**Endpoint:** `https://{your-instance}.efecte.com/api/v2/tickets`
+
+**Method:** GET
+
+**Query Parameters:**
+```
+assignee={assignee}
+modified_from={startDate}
+modified_to={endDate}
+status={status}
+include=timeLogs
+```
+
+**Headers:**
+```
+Authorization: Bearer {efecte_api_key}
+Content-Type: application/json
+```
+
+**Efecte API Key:**
+1. Kirjaudu Efecteen
+2. Mene **Admin** → **API Settings**
+3. **Generate API Key**
+4. Tallenna key turvallisesti
+
+### D) Transform Response
+
+**Output Format:**
+```json
+{
+  "tickets": [
+    {
+      "id": "EFT-12345",
+      "title": "VPN connection issues",
+      "category": "IT Support",
+      "subcategory": "Network",
+      "status": "Resolved",
+      "priority": "Medium",
+      "assignee": "matti.meikalainen@digia.com",
+      "created": "2026-12-01T08:00:00Z",
+      "resolved": "2026-12-01T16:30:00Z",
+      "timeLogs": [
+        {
+          "date": "2026-12-01",
+          "timeSpent": 0.5,
+          "description": "Initial investigation",
+          "user": "matti.meikalainen"
+        },
+        {
+          "date": "2026-12-01",
+          "timeSpent": 1.0,
+          "description": "VPN configuration fix",
+          "user": "matti.meikalainen"
+        }
+      ],
+      "totalTimeSpent": 1.5
+    }
+  ],
+  "totalTickets": 15,
+  "totalHours": 12.5
+}
+```
+
+**Transformation Script:**
+```javascript
+const tickets = response.data.map(ticket => {
+  const timeLogs = ticket.timeLogs || [];
+  
+  // Filter time logs by date range
+  const relevantLogs = timeLogs
+    .filter(log => {
+      const logDate = new Date(log.date);
+      return logDate >= new Date(input.startDate) && 
+             logDate <= new Date(input.endDate);
+    })
+    .map(log => ({
+      date: log.date,
+      timeSpent: log.hours, // Efecte uses hours directly
+      description: log.description || "",
+      user: log.user?.name || ""
+    }));
+  
+  const totalTimeSpent = relevantLogs.reduce((sum, log) => sum + log.timeSpent, 0);
+  
+  return {
+    id: ticket.id,
+    title: ticket.title,
+    category: ticket.category?.name || "",
+    subcategory: ticket.subcategory?.name || "",
+    status: ticket.status?.name || "",
+    priority: ticket.priority?.name || "",
+    assignee: ticket.assignee?.email || "",
+    created: ticket.created,
+    resolved: ticket.resolved,
+    timeLogs: relevantLogs,
+    totalTimeSpent: totalTimeSpent
+  };
+});
+
+const totalHours = tickets.reduce((sum, t) => sum + t.totalTimeSpent, 0);
+
+return {
+  tickets: tickets.filter(t => t.totalTimeSpent > 0),
+  totalTickets: tickets.length,
+  totalHours: totalHours
+};
+```
+
+### E) Rekisteröi Agent Actioniksi
+
+1. **Enable as Agent Action** ✅
+2. **Action Name:** `read_efecte_tickets`
+3. **Save & Deploy**
+
+---
+
+## 5. Efecte Orchestration #2: `readEfecteTimeLogs`
+
+### A) Luo Orchestration
+
+1. **New Orchestration** → Nimeä: `readEfecteTimeLogs`
+2. **Description:** "Fetches time logs for a specific Efecte ticket"
+
+### B) Input-parametrit
+
+```json
+{
+  "ticketId": {
+    "type": "string",
+    "description": "Efecte ticket ID",
+    "required": true
+  },
+  "startDate": {
+    "type": "string",
+    "format": "date",
+    "required": false
+  },
+  "endDate": {
+    "type": "string",
+    "format": "date",
+    "required": false
+  }
+}
+```
+
+### C) HTTP Call
+
+**Endpoint:** `https://{your-instance}.efecte.com/api/v2/tickets/{ticketId}/timelogs`
+
+**Method:** GET
+
+**Headers:** (samat kuin readEfecteTickets)
+
+### D) Transform Response
+
+```javascript
+const timeLogs = response.data
+  .filter(log => {
+    if (!input.startDate) return true;
+    const logDate = new Date(log.date);
+    return logDate >= new Date(input.startDate) && 
+           logDate <= new Date(input.endDate);
+  })
+  .map(log => ({
+    date: log.date,
+    timeSpent: log.hours,
+    description: log.description || "",
+    user: log.user?.name || ""
+  }));
+
+return {
+  ticketId: input.ticketId,
+  timeLogs: timeLogs,
+  totalHours: timeLogs.reduce((sum, log) => sum + log.timeSpent, 0)
+};
+```
+
+### E) Rekisteröi Agent Actioniksi
+
+1. **Enable as Agent Action** ✅
+2. **Action Name:** `read_efecte_time_logs`
+3. **Save & Deploy**
+
+---
+
+## 6. Deploy ja Testaa
+
+### A) Deploy App
+
+```bash
+# Upload päivitetty app
+wdcli app upload
+
+# Deploy tenantille
+wdcli app deploy
+```
+
+**Mitä tapahtuu deployssa:**
+- Orchestrationit rekisteröityvät Agent Actioneiksi automaattisesti
+- Agent skillit voivat kutsua niitä ilman lisäkonfiguraatiota
+- WID:t (timeEntryAssistantV2_kfwxnp/readCalendarEvents jne.) linkittyvät oikeisiin Orchestrationeihin
+
+### B) Testaa Yksittäiset Orchestrationit
+
+**Orchestration Builder:**
+1. Avaa Orchestration
+2. **Test** → Anna test-parametrit
+3. Tarkista response
+
+**Esimerkki test-parametrit (readCalendarEvents):**
+```json
+{
+  "startDate": "2026-12-01",
+  "endDate": "2026-12-07",
+  "includeTypes": ["meeting", "appointment"]
+}
+```
+
+### C) Testaa Agenttia
+
+**Developer Agent (Chat):**
+```
+Sinä: "Hei, hae minun kalenteritapahtumat tältä viikolta"
+
+Agentti käyttää: calendar-reader skill
+→ Kutsuu: read_calendar_events Agent Actionia
+→ Palauttaa: Listan tapahtumista
+
+Sinä: "Hae myös Jira-issueeni"
+
+Agentti käyttää: jira-issue-tracker skill
+→ Kutsuu: read_jira_issues Agent Actionia
+→ Palauttaa: Listan issueista + worklogeista
+
+Sinä: "Luo tuntikirjaukset näiden perusteella"
+
+Agentti:
+1. Yhdistää kalenteri + Jira datan
+2. Vertaa Workday-historiaan (time-entry-suggester)
+3. Ehdottaa puuttuvia kirjauksia
+4. Kysyy vahvistusta
+5. Luo kirjaukset
+```
+
+---
+
+## 7. Troubleshooting
+
+### Orchestration ei näy Agent Actionina
+
+**Tarkista:**
+1. ✅ "Enable as Agent Action" on päällä
+2. ✅ App on deployt tenant
+3. ✅ Orchestration on sama app kuin agent
+4. ✅ Odota 5-10 minuuttia deployn jälkeen
+
+**Korjaus:**
+```bash
+# Re-deploy
+wdcli app upload
+wdcli app deploy --force
+```
+
+### Authentication epäonnistuu
+
+**Kalenteri (OAuth2):**
+- Tarkista Azure AD / Google Cloud Console -konfiguraatio
+- Tarkista redirect URI
+- Tarkista token expiry
+
+**Jira / Efecte (API Key):**
+- Tarkista API key on voimassa
+- Tarkista Base64-enkoodaus
+- Tarkista domain/instance URL
+
+### Response-transformaatio epäonnistuu
+
+**Debug:**
+1. **Orchestration Builder** → **Test**
+2. **Console.log** transformation scriptissä
+3. Tarkista response-rakenne API-dokumentaatiosta
+
+**Vinkit:**
+- Käytä `JSON.stringify(response)` nähdäksesi koko rakenteen
+- Tarkista null/undefined arvot: `field?.subfield || ""`
+- Validoi date-formaatit
+
+### Agent ei löydä Orchestrationia
+
+**Tarkista skill-tiedosto:**
+```yaml
+tool-wids:
+  - name: read_calendar_events
+    wid: "timeEntryAssistantV2_kfwxnp/readCalendarEvents"
+    referenceId: timeEntryAssistantV2_kfwxnp
+```
+
+**Tarkista että:**
+- `wid` = `{appReferenceId}/{orchestrationName}`
+- `referenceId` = app:n referenceId (ei id!)
+- Orchestration-nimi täsmää (case-sensitive!)
+
+---
+
+## 8. Suorituskyvyn Optimointi
+
+### Rajoita haettua dataa
+
+**Jira JQL:**
+```sql
+assignee = currentUser() 
+AND updated >= startOfWeek() 
+AND updated <= endOfWeek()
+AND worklogAuthor = currentUser()
+```
+
+**Kalenteri:**
+- Hae max 2 viikkoa kerralla
+- Suodata personal-tapahtumat pois
+- Cache responset (Orchestration Builder)
+
+### Yhdistä kutsut
+
+**Älä:**
+```javascript
+// 10 erillistä kutsua
+issues.forEach(issue => {
+  call read_jira_worklogs(issue.key)
+})
+```
+
+**Tee:**
+```javascript
+// 1 kutsu, sisältää worklogs
+call read_jira_issues(includeWorklogs: true)
+```
+
+### Error Handling
+
+**Retry-logiikka:**
+```javascript
+let retries = 3;
+let response;
+
+while (retries > 0) {
+  try {
+    response = await httpClient.get(url);
+    break;
+  } catch (error) {
+    retries--;
+    if (retries === 0) throw error;
+    await sleep(1000); // Wait 1 second
+  }
+}
+```
+
+---
+
+## 9. Turvllisuus
+
+### API-avainten hallinta
+
+**ÄLÄ:**
+- ❌ Hardcode API-avaimia koodiin
+- ❌ Tallenna avaimia Git-repositoryyn
+- ❌ Jaa avaimia sähköpostissa
+
+**TEE:**
+- ✅ Käytä Orchestration Builderin Credentials-manageria
+- ✅ Rotoi avaimia säännöllisesti
+- ✅ Käytä minimum-oikeuksia (least privilege)
+
+### OAuth2 Best Practices
+
+**Kalenteri:**
+- Pyydä vain tarvittavat scopet: `Calendars.Read` (ei Write!)
+- Käytä refresh tokenia
+- Validoi redirect URI
+
+---
+
+## 10. Ylläpito
+
+### Monitoroi API-kutsuja
+
+**Tarkkaile:**
+- Rate limits (Jira: 100 req/min, Microsoft Graph: varies)
+- Response timeja
+- Error rates
+
+**Orchestration Builder:**
+- **Monitoring** → **API Call Logs**
+- Aseta alerts hälytyksiä varten
+
+### Päivitä säännöllisesti
+
+**API-versiot:**
+- Jira REST API v3
+- Microsoft Graph v1.0
+- Efecte v2
+
+**Tarkista quarterly:**
+- API deprecations
+- Uudet kentät/features
+- Security patches
+
+---
+
+## Yhteenveto
+
+Kun olet luonut kaikki 5 Orchestrationia, Time Entry Assistant osaa:
+
+✅ **Lukea kalenterin** → Ehdottaa kirjauksia kokousten perusteella  
+✅ **Lukea Jiran** → Synkronoi worklogs Workdayhin  
+✅ **Lukea Efecten** → Kirjaa tukitikettien työajat  
+✅ **Yhdistää datan** → Näyttää kokonaiskuvan työtunneista  
+✅ **Oppii historiasta** → Ehdottaa oikeita projekteja automaattisesti  
+
+**Onnea Orchestrationien luomiseen! 🚀**
+
+Jos tarvitset apua, katso:
+- [Orchestration Builder Documentation](https://developer.workday.com)
+- [Workday Community Forums](https://community.workday.com)
+- Tai kysy minulta lisää! 😊