# Maison La Ouini – Website

## Was du hast
- `index.html` – komplette Seite (Header, Hero, Dashboard, Shop, Drops, Login, Rabattcodes, Countdown, Warenkorb, Newsletter, Benachrichtigungen, Rechtliches). Läuft per Doppelklick, keine Installation nötig.
- `schema.sql` – Supabase-Datenbank mit Rollen, Row Level Security, serverseitiger Code-Prüfung und Bestell-Funktion.

## Wichtig: aktueller Stand
`index.html` speichert alle Daten im **localStorage deines Browsers** (Demo-Modus). Alles funktioniert (Login, Admin/Kunde, Drops anlegen, Bilder, Codes, Countdown, Warenkorb), aber nur auf diesem Gerät und **nicht sicher**: Admin-Rechte sind hier nur im Browser geprüft und jeder könnte sie umgehen. Für den Livebetrieb muss die Datenlogik auf Supabase umgestellt werden (`schema.sql` erzwingt die Rechte dann auf dem Server).

Demo-Admin: `admin@demo.local` / `Admin#2026` – vor Livegang entfernen.
Neue Registrierungen sind immer Kunden.

## Bilder
- Hero-Foto: Lege dein Kampagnenfoto als `hero.jpg` neben `index.html`.
- Produktbilder: Im Drop-Formular hochladen. Ohne Upload erscheint ein Platzhalter.

## Supabase einrichten (echtes Backend)
1. Projekt auf supabase.com anlegen.
2. `schema.sql` im SQL Editor ausführen.
3. Dich registrieren, dann `update profiles set role='admin' where email='deine@mail.de';`
4. Ich brauche von dir: **Project URL** und **anon public key** (Settings → API). Den service_role-Key niemals ins Frontend oder in den Chat geben.
5. Danach stelle ich die Datenzugriffe in `index.html` auf `supabase-js` um (Auth, Drops, Codes via `validate_discount_code`, Bestellung via `place_order`, Upload in Bucket `drop-images`).

## Noch offen vor dem Livegang
- Echte Rechtstexte (Impressum, Datenschutz, AGB, Widerruf) – aktuell Platzhalter.
- Zahlungsanbieter (z. B. Stripe) – Bestellungen werden bisher nur erfasst, nicht bezahlt.
- E-Mail-Versand (Passwort-Reset, Newsletter, Bestellbestätigung) über Supabase Auth bzw. einen Mail-Dienst.
- Echte Social-Links, Logo-Grafik (aktuell ein SVG-Wappen als Annäherung).
- Newsletter-Einwilligung (Double-Opt-in) nach DSGVO.
