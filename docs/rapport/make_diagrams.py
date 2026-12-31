#!/usr/bin/env python3
"""Dessine les schemas d'architecture du rapport (PNG) avec Pillow.

    python make_diagrams.py        ->  figures/architecture-logique.png
                                       figures/architecture-deploiement.png
"""
import os
from PIL import Image, ImageDraw, ImageFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "figures")
os.makedirs(OUT, exist_ok=True)
FONTS = r"C:\Windows\Fonts"


def font(size, bold=False):
    name = "segoeuib.ttf" if bold else "segoeui.ttf"
    return ImageFont.truetype(os.path.join(FONTS, name), size)


# Palette
INK = (30, 41, 59)
MUTED = (100, 116, 139)
LINE = (71, 85, 105)
C_CLIENT = ((219, 234, 254), (59, 130, 246))
C_EDGE = ((254, 243, 199), (217, 119, 6))
C_APP = ((220, 252, 231), (22, 163, 74))
C_LIB = ((237, 233, 254), (124, 58, 237))
C_DATA = ((255, 228, 230), (225, 29, 72))
C_EXT = ((241, 245, 249), (100, 116, 139))
C_OPS = ((207, 250, 254), (8, 145, 178))


class Canvas:
    def __init__(self, w, h):
        self.s = 2  # supersampling
        self.img = Image.new("RGB", (w * self.s, h * self.s), "white")
        self.d = ImageDraw.Draw(self.img)
        self.w, self.h = w, h

    def _p(self, v):
        return int(v * self.s)

    def box(self, x, y, w, h, colors, title, lines=(), title_size=20, line_size=15, radius=14):
        fill, edge = colors
        self.d.rounded_rectangle(
            [self._p(x), self._p(y), self._p(x + w), self._p(y + h)],
            radius=self._p(radius), fill=fill, outline=edge, width=self._p(2.5))
        ft = font(self._p(title_size), True)
        fl = font(self._p(line_size))
        total = title_size + 6 + sum(line_size + 4 for _ in lines)
        cy = y + (h - total) / 2
        self.d.text((self._p(x + w / 2), self._p(cy)), title, font=ft, fill=INK, anchor="ma")
        cy += title_size + 8
        for ln in lines:
            self.d.text((self._p(x + w / 2), self._p(cy)), ln, font=fl, fill=MUTED, anchor="ma")
            cy += line_size + 4

    def label(self, x, y, text, size=15, bold=False, color=MUTED, anchor="la"):
        self.d.text((self._p(x), self._p(y)), text, font=font(self._p(size), bold), fill=color, anchor=anchor)

    def band(self, x, y, w, h, text):
        self.d.rounded_rectangle([self._p(x), self._p(y), self._p(x + w), self._p(y + h)],
                                 radius=self._p(10), outline=(203, 213, 225), width=self._p(1.5))
        self.label(x + 14, y + 8, text.upper(), 13, True, (148, 163, 184))

    def arrow(self, p1, p2, text="", both=False, dashed=False, text_off=(0, -16), color=LINE):
        x1, y1 = p1
        x2, y2 = p2
        if dashed:
            import math
            L = math.hypot(x2 - x1, y2 - y1)
            n = int(L / 14)
            for i in range(0, n, 2):
                a = i / n
                b = min((i + 1) / n, 1)
                self.d.line([self._p(x1 + (x2 - x1) * a), self._p(y1 + (y2 - y1) * a),
                             self._p(x1 + (x2 - x1) * b), self._p(y1 + (y2 - y1) * b)],
                            fill=color, width=self._p(2.2))
        else:
            self.d.line([self._p(x1), self._p(y1), self._p(x2), self._p(y2)], fill=color, width=self._p(2.4))
        self._head(x2, y2, x1, y1, color)
        if both:
            self._head(x1, y1, x2, y2, color)
        if text:
            mx, my = (x1 + x2) / 2 + text_off[0], (y1 + y2) / 2 + text_off[1]
            tw = self.d.textlength(text, font=font(self._p(13)))
            pad = 4
            self.d.rectangle([self._p(mx) - tw / 2 - self._p(pad), self._p(my) - self._p(2),
                              self._p(mx) + tw / 2 + self._p(pad), self._p(my) + self._p(17)], fill="white")
            self.d.text((self._p(mx), self._p(my)), text, font=font(self._p(13)), fill=INK, anchor="ma")

    def _head(self, x, y, fx, fy, color):
        import math
        ang = math.atan2(y - fy, x - fx)
        size = 11
        pts = [(x, y),
               (x - size * math.cos(ang - 0.4), y - size * math.sin(ang - 0.4)),
               (x - size * math.cos(ang + 0.4), y - size * math.sin(ang + 0.4))]
        self.d.polygon([(self._p(a), self._p(b)) for a, b in pts], fill=color)

    def save(self, name):
        img = self.img.resize((self.w * 2 // 1, self.h * 2 // 1), Image.LANCZOS) if False else self.img
        img = self.img.resize((self.w * 2, self.h * 2), Image.LANCZOS)
        path = os.path.join(OUT, name)
        img.save(path, optimize=True)
        print("ecrit", path, img.size)


# ------------------------------------------------------------------ 1. architecture logique
def logique():
    W, H = 1500, 1010
    c = Canvas(W, H)
    c.label(W / 2, 14, "Architecture logique d'EduPlatform", 28, True, INK, "ma")

    # Clients
    c.band(30, 62, 1440, 118, "Clients")
    c.box(180, 92, 460, 72, C_CLIENT, "Navigateur web", ["Étudiant · Instructeur · Administrateur"])
    c.box(860, 92, 460, 72, C_CLIENT, "Application mobile Flutter", ["Android (APK) · mêmes rôles"])

    # Edge
    c.band(30, 200, 1440, 104, "Point d'entrée")
    c.box(430, 226, 640, 62, C_EDGE, "Nginx — reverse proxy HTTPS (443)",
          ["Certificat Let's Encrypt · /  ·  /api  ·  /hubs  ·  /uploads"], 19, 14)

    # Applications
    c.band(30, 324, 1440, 214, "Applications (.NET 10)")
    c.box(90, 356, 560, 86, C_APP, "EduPlatform.Web — Blazor Server",
          ["Interface web interactive (Razor, CSS, JavaScript)", "Pages étudiant, instructeur, administrateur"])
    c.box(850, 356, 560, 86, C_APP, "EduPlatform.API — ASP.NET Core",
          ["API REST + SignalR (notifications temps réel)", "Authentification JWT · rôles · limitation de débit"])
    c.box(90, 462, 330, 62, C_LIB, "EduPlatform.Core", ["Modèles · services · validation"], 17, 13)
    c.box(450, 462, 330, 62, C_LIB, "EduPlatform.Data", ["EF Core · dépôts Cassandra · cache"], 17, 13)
    c.box(810, 462, 330, 62, C_LIB, "EduPlatform.BigData", ["Kafka · analyses · ML.NET"], 17, 13)
    c.box(1170, 462, 240, 62, C_LIB, "EduPlatform.Tests", ["xUnit · intégration"], 17, 13)

    # Data
    c.band(30, 558, 1440, 232, "Données et infrastructure")
    c.box(60, 598, 255, 160, C_DATA, "PostgreSQL 16", ["Utilisateurs, cours,", "modules, inscriptions,", "avis, journal d'audit"], 18, 13)
    c.box(335, 598, 255, 160, C_DATA, "Cassandra 4.1", ["Activités des élèves,", "résultats de tests,", "historique du chatbot"], 18, 13)
    c.box(610, 598, 255, 160, C_DATA, "Redis 7.2", ["Cache du catalogue,", "protection contre les", "tentatives de connexion"], 18, 13)
    c.box(1160, 598, 255, 160, C_DATA, "Kafka + Zookeeper", ["Flux d'événements :", "activités et résultats", "de tests"], 18, 13)
    c.box(885, 598, 255, 160, C_DATA, "Stockage de médias", ["Fichiers du serveur ou", "stockage objet S3", "(RustFS, optionnel)"], 18, 13)

    # External
    c.band(30, 810, 1440, 118, "Services externes (optionnels, appelés par l'API)")
    c.box(150, 842, 330, 68, C_EXT, "Stripe", ["Paiement en ligne"], 18, 13)
    c.box(585, 842, 330, 68, C_EXT, "OpenAI", ["Assistant conversationnel"], 18, 13)
    c.box(1020, 842, 330, 68, C_EXT, "Let's Encrypt", ["Certificats HTTPS"], 18, 13)

    # Legend
    c.label(40, 950, "Flux principaux :", 14, True, INK)
    c.label(40, 972, "navigateur / mobile → Nginx → Web (pages) et API (données) ;  API → PostgreSQL, Cassandra, Redis ;  API → Kafka → consommateur → Cassandra.", 14)

    # arrows
    c.arrow((410, 164), (610, 226), "HTTPS")
    c.arrow((1090, 164), (890, 226), "HTTPS + SignalR")
    c.arrow((560, 288), (370, 356), "pages")
    c.arrow((940, 288), (1130, 356), "/api  /hubs")
    c.arrow((650, 399), (850, 399), "HTTP interne", both=True, text_off=(0, -20))
    # l'application s'appuie sur les bibliotheques ; la couche Data parle aux bases, BigData a Kafka
    c.arrow((300, 442), (255, 462))
    c.arrow((900, 442), (640, 462))
    c.arrow((1000, 442), (975, 462))
    grey = (148, 163, 184)
    c.arrow((560, 524), (187, 598), "", color=grey)
    c.arrow((600, 524), (462, 598), "", color=grey)
    c.arrow((640, 524), (737, 598), "", color=grey)
    c.arrow((700, 524), (1012, 598), "", color=grey)
    c.arrow((975, 524), (1287, 598), "", color=grey)
    c.save("architecture-logique.png")


# ------------------------------------------------------------------ 2. deploiement
def deploiement():
    W, H = 1500, 930
    c = Canvas(W, H)
    c.label(W / 2, 14, "Architecture de déploiement (production)", 28, True, INK, "ma")

    c.box(40, 80, 260, 84, C_CLIENT, "Utilisateurs", ["Navigateurs · application mobile"], 19, 13)
    c.box(40, 380, 260, 100, C_OPS, "GitHub", ["Dépôt du code", "GitHub Actions (CI)"], 19, 13)
    c.box(40, 640, 260, 100, C_OPS, "Poste du développeur", ["git push · tests", "scripts de test E2E"], 19, 13)

    # VPS
    c.d.rounded_rectangle([c._p(360), c._p(70), c._p(1470), c._p(880)], radius=c._p(18),
                          outline=(100, 116, 139), width=c._p(3))
    c.label(380, 82, "VPS Hostinger KVM 2 — Ubuntu 24.04 · 2 vCPU · 8 Go de RAM · 100 Go de disque", 16, True, INK)
    c.label(380, 106, "Pare-feu UFW (ports 22, 80, 443) · fail2ban · mises à jour automatiques · connexion SSH par clé", 14)

    c.band(380, 140, 1070, 706, "Docker Compose — réseau interne isolé (seul Nginx est exposé)")
    c.box(420, 180, 300, 84, C_EDGE, "nginx", ["HTTPS 443 · HTTP 80 → HTTPS", "en-têtes de sécurité (HSTS…)"], 19, 13)
    c.box(760, 180, 300, 84, C_OPS, "certbot", ["Renouvellement automatique", "du certificat (toutes les 12 h)"], 19, 13)
    c.box(420, 320, 300, 84, C_APP, "web", ["Blazor Server", "(image .NET 10)"], 19, 13)
    c.box(760, 320, 300, 84, C_APP, "api", ["ASP.NET Core", "(image .NET 10)"], 19, 13)
    c.box(1100, 320, 320, 84, C_EXT, "Médias", ["Volume « uploads »", "(miniatures, ressources)"], 19, 13)

    c.box(420, 470, 230, 96, C_DATA, "postgres", ["PostgreSQL 16", "volume persistant"], 18, 13)
    c.box(670, 470, 230, 96, C_DATA, "cassandra", ["Cassandra 4.1", "volume persistant"], 18, 13)
    c.box(920, 470, 230, 96, C_DATA, "redis", ["Redis 7.2", "volume persistant"], 18, 13)
    c.box(1170, 470, 250, 96, C_DATA, "kafka + zookeeper", ["Flux d'événements", "volumes persistants"], 18, 13)

    c.box(420, 640, 480, 96, C_OPS, "Déploiement (deploy.sh)", ["git pull → sauvegarde → build des images → démarrage", "→ contrôle de santé → tests de fumée"], 18, 13)
    c.box(940, 640, 480, 96, C_OPS, "Sauvegardes (cron)", ["Chaque nuit à 02:30 : PostgreSQL + Cassandra + médias + clés", "Test de restauration le dimanche · copie hors site possible"], 18, 13)
    c.label(400, 770, "Les secrets (mot de passe de base, clé JWT) vivent uniquement dans .env.production (droits 600), jamais dans le dépôt.", 14)
    c.label(400, 794, "Le nom de domaine est fourni par l'hébergeur : srv2324033.hstgr.cloud (certificat valide, renouvelé automatiquement).", 14)

    # arrows
    c.arrow((300, 122), (420, 222), "HTTPS")
    c.arrow((570, 264), (570, 320))
    c.arrow((640, 264), (860, 320), "/api  /hubs", text_off=(30, 6))
    c.arrow((720, 362), (760, 362), "", both=True)
    c.arrow((860, 404), (535, 470), "")
    c.arrow((860, 404), (785, 470), "")
    c.arrow((860, 404), (1035, 470), "")
    c.arrow((860, 404), (1295, 470), "")
    c.arrow((1060, 362), (1100, 362))
    c.arrow((300, 430), (420, 690), "git pull", dashed=True, text_off=(-8, -10))
    c.arrow((170, 640), (170, 480), "push", text_off=(26, 0))
    c.arrow((300, 690), (360, 690), "SSH", text_off=(0, -20))
    c.save("architecture-deploiement.png")


if __name__ == "__main__":
    logique()
    deploiement()
