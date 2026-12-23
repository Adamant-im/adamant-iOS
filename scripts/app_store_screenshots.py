#!/usr/bin/env python3
"""Make App Store pictures: put raw screenshots into device frames and add localized captions.

Raw screenshots are named <raw_folder>/<iphone|ipad>/<locale>/<screen>.png, where the locale is
one of the folders in AppStore/metadata and the screen is one of the keys in CAPTIONS.
Requires Pillow with Raqm (the Arabic text is not shaped without it).
"""

import argparse
import functools
import pathlib
import sys
from concurrent.futures import ProcessPoolExecutor

from PIL import Image, ImageDraw, ImageFilter, ImageFont, features

ROOT = pathlib.Path(__file__).resolve().parent.parent
FONTS = ROOT / "Adamant/Assets/Fonts"
SYSTEM_FONTS = pathlib.Path("/System/Library/Fonts")

# Sizes that the App Store requires, it scales them down for smaller devices
DEVICES = {
    "iphone": {"size": (1320, 2868), "width": 0.80, "top": 0.262, "bezel": 0.022, "radius": 0.145, "title": 96, "text": 56},
    "ipad": {"size": (2064, 2752), "width": 0.83, "top": 0.245, "bezel": 0.028, "radius": 0.045, "title": 112, "text": 66},
}

# Title and text of every screen, in the order they are shown in the App Store
CAPTIONS = {
    "account": {
        "en-US": ("Anonymous and encrypted", "No phone numbers. Secured\nwith Bitcoin-grade encryption"),
        "ru": ("Анонимный и защищённый", "Без номера телефона.\nШифрование уровня Биткоина"),
        "de-DE": ("Anonym und verschlüsselt", "Keine Telefonnummer. Verschlüsselung\nauf Bitcoin-Niveau"),
        "es-ES": ("Anónimo y cifrado", "Sin número de teléfono. Con un cifrado\nal nivel de Bitcoin"),
        "fr-FR": ("Anonyme et chiffré", "Sans numéro de téléphone. Un chiffrement\ndigne de Bitcoin"),
        "ja": ("匿名で、暗号化", "電話番号は不要。\nビットコイン水準の暗号技術で保護"),
        "zh-Hans": ("匿名且加密", "无需手机号码，\n采用比特币级别的加密技术"),
        "ar-SA": ("مجهول الهوية ومشفّر", "بلا رقم هاتف.\nتشفير بمستوى بيتكوين"),
    },
    "chats": {
        "en-US": ("Unstoppable", "Censorship is impossible\ndue to the nature of blockchain"),
        "ru": ("Не остановить", "Цензура невозможна\nблагодаря природе блокчейна"),
        "de-DE": ("Unaufhaltsam", "Zensur ist dank Blockchain\nunmöglich"),
        "es-ES": ("Imparable", "La censura es imposible\ngracias a la blockchain"),
        "fr-FR": ("Inarrêtable", "La censure est impossible\ngrâce à la blockchain"),
        "ja": ("止められない", "ブロックチェーンだから\n検閲は不可能"),
        "zh-Hans": ("势不可挡", "区块链的特性\n使审查无从实现"),
        "ar-SA": ("لا يمكن إيقافه", "الرقابة مستحيلة\nبفضل طبيعة سلسلة الكتل"),
    },
    "transfers": {
        "en-US": ("Crypto in chats", "Send and receive\ncryptocurrencies"),
        "ru": ("Криптовалюты в чатах", "Отправляйте и получайте\nкриптовалюты"),
        "de-DE": ("Krypto im Chat", "Kryptowährungen senden\nund empfangen"),
        "es-ES": ("Cripto en los chats", "Envía y recibe\ncriptomonedas"),
        "fr-FR": ("Crypto dans les chats", "Envoyez et recevez\ndes cryptomonnaies"),
        "ja": ("チャットで暗号資産", "暗号資産を\n送受信できます"),
        "zh-Hans": ("聊天中的加密货币", "收发\n加密货币"),
        "ar-SA": ("عملات رقمية في المحادثات", "أرسل العملات الرقمية\nواستقبلها"),
    },
    "files": {
        "en-US": ("Decentralized file sharing", "Send files and media\nthrough IPFS"),
        "ru": ("Файлы без посредников", "Отправляйте файлы и медиа\nчерез IPFS"),
        "de-DE": ("Dateien ohne Mittelsmann", "Dateien und Medien\nüber IPFS senden"),
        "es-ES": ("Archivos descentralizados", "Envía archivos, fotos y vídeos\npor IPFS"),
        "fr-FR": ("Fichiers décentralisés", "Envoyez des fichiers, photos et vidéos\nvia IPFS"),
        "ja": ("分散型ファイル共有", "ファイルや写真、動画を\nIPFSで送信"),
        "zh-Hans": ("去中心化文件分享", "通过 IPFS\n发送文件和媒体"),
        "ar-SA": ("مشاركة ملفات لامركزية", "أرسل الملفات والوسائط\nدون وسطاء"),
    },
    "wallets": {
        "en-US": ("Non-custodial wallet", "Nobody but you can\naccess your crypto"),
        "ru": ("Некастодиальный кошелёк", "Доступ к криптовалюте\nтолько у вас"),
        "de-DE": ("Non-Custodial-Wallet", "Niemand außer dir hat Zugriff\nauf deine Kryptowährungen"),
        "es-ES": ("Monedero sin custodia", "Nadie más que tú puede\nacceder a tus criptomonedas"),
        "fr-FR": ("Portefeuille non dépositaire", "Vous seul avez accès\nà vos cryptomonnaies"),
        "ja": ("ノンカストディアルウォレット", "あなたの暗号資産に\nアクセスできるのはあなただけ"),
        "zh-Hans": ("非托管钱包", "只有您能动用\n自己的加密货币"),
        "ar-SA": ("محفظة غير وصائية", "لا أحد سواك يمكنه\nالوصول إلى عملاتك"),
    },
    "nodes": {
        "en-US": ("Don’t trust, verify", "Open source code, public nodes.\nOr run your own"),
        "ru": ("Не доверяйте, проверяйте", "Открытый код и публичные ноды.\nИли запустите свою"),
        "de-DE": ("Nicht vertrauen, prüfen", "Offener Quellcode, öffentliche Knoten.\nOder betreibe deinen eigenen"),
        "es-ES": ("No confíes, verifica", "Código abierto y nodos públicos.\nO usa tu propio nodo"),
        "fr-FR": ("Vérifiez par vous-même", "Code ouvert et nœuds publics.\nOu utilisez le vôtre"),
        "ja": ("信頼より、検証を", "オープンソースと公開ノード。\n自分のノードも使えます"),
        "zh-Hans": ("无需信任，尽可验证", "代码开源，节点公开，\n也可以使用自己的节点"),
        "ar-SA": ("لا تثق، بل تحقق", "شيفرة مفتوحة المصدر وعُقد عامة.\nأو شغّل عقدتك الخاصة"),
    },
}

TITLE_COLOR = (17, 20, 24)
TEXT_COLOR = (38, 44, 52)


def font(locale, size, bold):
    if locale == "ar-SA":
        result = ImageFont.truetype(SYSTEM_FONTS / "SFArabic.ttf", size)
        result.set_variation_by_name("Semibold" if bold else "Regular")
        return result
    if locale == "ja":
        return ImageFont.truetype(SYSTEM_FONTS / f"ヒラギノ角ゴシック {'W6' if bold else 'W3'}.ttc", size)
    if locale == "zh-Hans":
        return ImageFont.truetype(SYSTEM_FONTS / "Hiragino Sans GB.ttc", size, index=2 if bold else 0)
    return ImageFont.truetype(FONTS / f"Exo+2_{'700' if bold else '500'}_normal.ttf", size)


@functools.lru_cache
def background(size):
    """Soft waves behind the device"""
    width, height = size[0] // 4, size[1] // 4
    image = Image.new("RGB", (width, height), (222, 226, 234))
    waves = [
        ((-0.45, 0.10, 0.75, 0.62), (208, 216, 226)),
        ((0.35, -0.12, 1.60, 0.30), (232, 235, 241)),
        ((-0.30, 0.42, 1.10, 1.10), (188, 201, 214)),
        ((0.30, 0.55, 1.50, 1.25), (201, 212, 223)),
        ((-0.55, 0.72, 0.55, 1.30), (214, 222, 231)),
    ]
    for box, color in waves:
        layer = Image.new("L", image.size, 0)
        ImageDraw.Draw(layer).ellipse([box[0] * width, box[1] * height, box[2] * width, box[3] * height], fill=255)
        image.paste(color, mask=layer.filter(ImageFilter.GaussianBlur(width / 160)))
    return image.resize(size, Image.LANCZOS)


def rounded(size, radius):
    scale = 2
    mask = Image.new("L", (size[0] * scale, size[1] * scale), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size[0] * scale - 1, size[1] * scale - 1], radius * scale, fill=255)
    return mask.resize(size, Image.LANCZOS)


def draw_text(draw, center, top, text, locale, size, bold, max_width, color):
    """Draws centered lines, makes the font smaller if a line is too wide. Returns the bottom"""
    options = {"direction": "rtl", "language": "ar"} if locale == "ar-SA" else {}
    lines = text.split("\n")
    while max(draw.textlength(line, font(locale, size, bold), **options) for line in lines) > max_width:
        size -= 2
    for line in lines:
        draw.text((center, top), line, color, font(locale, size, bold), anchor="ma", **options)
        top += int(size * 1.28)
    return top


def compose(raw, device, locale, title, text):
    spec = DEVICES[device]
    width, height = spec["size"]
    image = background(spec["size"]).copy()
    draw = ImageDraw.Draw(image)

    top = draw_text(draw, width // 2, int(height * 0.052), title, locale, spec["title"], True, width * 0.9, TITLE_COLOR)
    draw_text(draw, width // 2, top + int(height * 0.016), text, locale, spec["text"], False, width * 0.88, TEXT_COLOR)

    outer_width = int(width * spec["width"])
    bezel = int(outer_width * spec["bezel"])
    screen_width = outer_width - bezel * 2
    screen = raw.convert("RGB").resize((screen_width, round(raw.height * screen_width / raw.width)), Image.LANCZOS)
    outer = (outer_width, screen.height + bezel * 2)
    radius = int(outer_width * spec["radius"])
    left, device_top = (width - outer_width) // 2, int(height * spec["top"])

    shadow = Image.new("L", (width, height), 0)
    ImageDraw.Draw(shadow).rounded_rectangle([left, device_top + 24, left + outer[0], device_top + outer[1]], radius, fill=110)
    image.paste((60, 74, 92), mask=shadow.filter(ImageFilter.GaussianBlur(36)))

    rim = 5
    image.paste((122, 130, 140), (left - rim, device_top - rim), rounded((outer[0] + rim * 2, outer[1] + rim * 2), radius + rim))
    image.paste((8, 9, 11), (left, device_top), rounded(outer, radius))
    image.paste(screen, (left + bezel, device_top + bezel), rounded(screen.size, radius - bezel))
    return image


def make_picture(raw_path, output_path, device, locale, title, text):
    output_path.parent.mkdir(parents=True, exist_ok=True)
    with Image.open(raw_path) as raw:
        compose(raw, device, locale, title, text).save(output_path)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("raw_folder", type=pathlib.Path)
    parser.add_argument("output", type=pathlib.Path, nargs="?", default=ROOT / "AppStore/screenshots")
    arguments = parser.parse_args()
    if not features.check("raqm"):
        sys.exit("Pillow is built without Raqm")

    missing = []
    jobs = []

    for device in DEVICES:
        for number, (screen, captions) in enumerate(CAPTIONS.items(), 1):
            for locale, caption in captions.items():
                path = arguments.raw_folder / device / locale / f"{screen}.png"
                if path.exists():
                    jobs.append((path, arguments.output / locale / f"{device}-{number}-{screen}.png", device, locale, *caption))
                else:
                    missing.append(str(path))

    with ProcessPoolExecutor(max_workers=4) as pool:
        for result in [pool.submit(make_picture, *job) for job in jobs]:
            result.result()

    if missing:
        sys.exit("No raw screenshots:\n" + "\n".join(missing))


if __name__ == "__main__":
    main()
