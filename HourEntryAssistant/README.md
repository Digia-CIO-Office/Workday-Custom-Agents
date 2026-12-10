+# Time Entry Assistant v2 🤖⏰
+
+**Älykäs tuntikirjausavustaja joka oppii sinun tavoistasi!**
+
+## Mitä tämä tekee?
+
+Time Entry Assistant auttaa sinua kirjaamaan työtunnit Workdayhin automaattisesti. Se:
+
+- 🧠 **Oppii historiasta** - Muistaa mihin projekteihin olet aiemmin kirjannut tunteja
+- 🎯 **Ehdottaa projekteja** - Tunnistaa avainsanat ja ehdottaa oikeaa projektia automaattisesti
+- 📅 **Lukee kalenterin** - Näkee kokouksesi ja blokatut ajat (vaatii konfiguraation)
+- 🎫 **Seuraa Jiraa** - Synkronoi Jiran worklogs Workdayhin (vaatii konfiguraation)
+- 🆘 **Seuraa Efecteä** - Kirjaa IT-tuki- ja HR-tikettien työajat (vaatii konfiguraation)
+- ✅ **Kysyy aina vahvistuksen** - Ei koskaan kirjaa mitään ilman lupaasi
+
+## Pika-aloitus
+
+### 1. Deploy sovellus
+
+```bash
+# Upload App Hubiin
+wdcli app upload
+
+# Deploy tenantille
+wdcli app deploy
+```
+
+### 2. Käytä agenttia
+
+**Yksinkertainen esimerkki:**
+```
+Sinä: "Confluence Cloud Migration palaveri 1h tänään"
+
+Agentti:
+✅ Haki historian
+✅ Löysi aiemman kirjauksen samalle projektille
+✅ Ehdotti: PROJ-107659 Confluence Cloud Migration
+✅ Kysyi vahvistuksen
+✅ Loi kirjauksen
+
+Muista lähettää kirjaus hyväksyntään Workdayssa!
+```
+
+**Viikkokirjaus:**
+```
+Sinä: "Luo tuntikirjaukset viime viikolta"
+
+Agentti:
+✅ Haki historian
+✅ Analysoi kommentit
+✅ Ehdotti kirjauksia päivittäin
+✅ Loi kirjaukset vahvistuksesi jälkeen
+```
+
+## Ominaisuudet
+
+### ✅ Toimii heti (ei vaadi konfiguraatiota):
+
+#### time-entry-suggester
+- Lukee Workday-historian (3-4 viikkoa taaksepäin)
+- Analysoi kommentteja ja tunnistaa avainsanoja
+- Ehdottaa projekteja/taskeja automaattisesti
+- Luo kirjaukset Workday Time Tracking -järjestelmään
+- Käsittelee virheet älykkäästi (projektirooli, Do Not Bill, jne.)
+
+**Esimerkki:**
+```
+Historia: "Team Forms läpikäynti" → Internal meetings (25.11)
+Sinä: "Team Forms palaveri 0.5h"
+→ Agentti: "Kirjataanko samalle taskille?" ✅
+```
+
+### 🔧 Vaatii konfiguraation (valinnainen):
+
+#### calendar-reader
+- Lukee Microsoft 365 / Google Calendar -tapahtumat
+- Tunnistaa työhön liittyvät kokoukset
+- Ehdottaa tuntikirjauksia kalenterin perusteella
+
+#### jira-issue-tracker
+- Hakee Jira-issuet ja worklogs
+- Vertaa Jiran ja Workdayn tunteja
+- Tunnistaa puuttuvat kirjaukset
+- Mappaa Jira-projektit Workday-projekteihin
+
+#### efecte-ticket-tracker
+- Hakee IT-tuki- ja HR-tiketit
+- Analysoi tiketteihin käytettyä aikaa
+- Ehdottaa tuntikirjauksia tikettien perusteella
+
+## Integraatioiden konfigurointi
+
+**Integraatiot ovat valinnaisia** - agentti toimii ilman niitä!
+
+Jos haluat ottaa integraatiot käyttöön:
+
+1. **Lue ohjeet:** [ORCHESTRATION_SETUP_GUIDE.md](/scratch/ORCHESTRATION_SETUP_GUIDE.md)
+2. **Luo Orchestrationit** Orchestration Builderissa:
+   - `readCalendarEvents` (kalenteri)
+   - `readJiraIssues` + `readJiraWorklogs` (Jira)
+   - `readEfecteTickets` + `readEfecteTimeLogs` (Efecte)
+3. **Rekisteröi Agent Actioneiksi**
+4. **Deploy uudelleen**
+
+## Arkkitehtuuri
+
+```
+Time Entry Assistant (time-entry-assistant.agent)
+├── time-entry-suggester.agentskill ✅ TOIMII HETI
+│   ├── get_time_worker (Workday MCP tool)
+│   ├── find_time_blocks (Workday MCP tool)
+│   ├── find_worker_time_totals (Workday MCP tool)
+│   ├── create_worker_time_block (Workday MCP tool)
+│   └── get_worktag_values (Workday MCP tool)
+│
+├── calendar-reader.agentskill 🔧 Vaatii Orchestrationin
+│   └── read_calendar_events (Agent Action / Orchestration)
+│
+├── jira-issue-tracker.agentskill 🔧 Vaatii Orchestrationin
+│   ├── read_jira_issues (Agent Action / Orchestration)
+│   └── read_jira_worklogs (Agent Action / Orchestration)
+│
+└── efecte-ticket-tracker.agentskill 🔧 Vaatii Orchestrationin
+    ├── read_efecte_tickets (Agent Action / Orchestration)
+    └── read_efecte_time_logs (Agent Action / Orchestration)
+```
+
+## Tekninen info
+
+**App Type:** Custom Agent (Workday Framework)  
+**App Reference ID:** `timeEntryAssistantV2_kfwxnp`  
+**Model:** Claude Sonnet (Anthropic)  
+
+**Komponentit:**
+- 1× `.agent` (time-entry-assistant)
+- 4× `.agentskill` (time-entry-suggester, calendar-reader, jira-issue-tracker, efecte-ticket-tracker)
+- 5× Workday MCP tools (time-entry-suggester käyttää näitä)
+- 5× Agent Actions (placeholder, luo Orchestrationeina)
+
+## Tärkeää tietää
+
+### Turvallisuus
+- ✅ Agentti kysyy **AINA** vahvistuksen ennen kirjaamista
+- ✅ Ei koskaan arvaa tai oleta projekteja
+- ✅ Näyttää selkeän yhteenvedon ennen toimenpiteitä
+- ✅ Käyttää vain sinulle sallittuja Workday-työkaluja
+
+### Kirjausten tila
+- 📝 Kirjaukset luodaan tilaan **"Not Submitted"**
+- ⚠️ **Sinun täytyy** lähettää ne hyväksyntään Workdayssa
+- 💡 Agentti muistuttaa tästä jokaisen kirjauksen jälkeen
+
+### Historian oppiminen
+Agentti analysoi aiempia kirjauksiasi:
+- Kommentit → Avainsanat → Projekti-ehdotukset
+- Projekti WID:t → Suora linkki oikeaan taskiin
+- Projektirooli → Muistaa mikä rooli toimi aiemmin
+- Do Not Bill → Muistaa laskutusasetukset
+
+## Troubleshooting
+
+### "En pysty tunnistamaan käyttäjääsi"
+→ Tarkista että olet kirjautunut Workday-tenanttiin
+
+### "Projekti ei toimi tänään"
+→ Agentti näyttää kaikki käytettävissä olevat projektit historiasta  
+→ Valitse toinen projekti listasta
+
+### "Integraatio ei vastaa"
+→ Tarkista että Orchestration on deployt  
+→ Tarkista API-avaimet ja oikeudet  
+→ Lue [ORCHESTRATION_SETUP_GUIDE.md](/scratch/ORCHESTRATION_SETUP_GUIDE.md)
+
+### "Kirjaus epäonnistui"
+→ Agentti kokeilee automaattisesti:
+  1. Lisää projektiroolin (historiasta)
+  2. Merkitsee "Do Not Bill" (jos projekti vaatii)
+  3. Kokeilee toista projektia (jos ensimmäinen ei toimi)
+
+## Kehitysideat / Roadmap
+
+Tulevaisuudessa voisi lisätä:
+- [ ] Viikkoraportti (yhteenveto kirjauksista)
+- [ ] Puuttuvien päivien tunnistus (8h/pv)
+- [ ] Projekti-favoriitin tallennus
+- [ ] Bulkki-kirjaus (useita päiviä kerralla)
+- [ ] Excel/CSV-import (tuo kirjaukset tiedostosta)
+- [ ] Teams-notifikaatiot (muistutukset kirjata tunnit)
+- [ ] Slack-integraatio
+- [ ] Automaattinen projekti-mappaus (Jira ↔ Workday)
+
+## Tekijä
+
+Luotu Workday Developer Agent -ympäristössä 🤖
+
+**Lisenssi:** Workday Extend App  
+**Versio:** 2.0  
+**Päivitetty:** 2026-12-09
+
+---
+
+**Kysymyksiä? Ongelmia?**  
+Lue [ORCHESTRATION_SETUP_GUIDE.md](/scratch/ORCHESTRATION_SETUP_GUIDE.md) tai kysy Workday Developer Agent -chatissa!
+
+**Valmis deployaamaan?**
+```bash
+wdcli app upload && wdcli app deploy
+```
+
+🚀 **Hyvää tuntikirjausta!**

## Käyttö
- Loppukäyttäjät: QUICK_START.md
- Admin: SHARING_GUIDE.md

## Deployment
.\deploy.ps1
