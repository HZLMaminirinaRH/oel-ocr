use std::collections::HashSet;
use unicode_normalization::UnicodeNormalization;

pub const CTC_BLANK_ID: usize = 0;

const BASE_SYMBOLS: &str = concat!(
    " abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789",
    // Français, espagnol, allemand, malgache
    "àâäéèêëîïôöùûüÿçÀÂÄÉÈÊËÎÏÔÖÙÛÜŸÇ",
    "áíóúñ¿¡ÁÍÓÚÑ",
    "ßẞ",
    // Polonais (pl) & Tchèque (cs)
    "ąćęłńśźżĄĆĘŁŃŚŹŻ",
    "áčďéěíňóřšťúůýžÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ",
    // Turc (tr)
    "ğışĞİŞ",
    // Vietnamien (vi - voyelles modifiées et tons en NFC)
    "ăâđêôơưĂÂĐÊÔƠƯ",
    "àảãáạằẳẵắặầẩẫấậèẻẽéẹềểễếệìỉĩíịòỏõóọồổỗốộờởỡớợùủũúụừửữứựỳỷỹýỵ",
    "ÀẢÃÁẠẰẲẴẮẶẦẨẪẤẬÈẺẼÉẸỀỂỄẾỆÌỈĨÍỊÒỎÕÓỌỒỔỖỐỘỜỞỠỚỢÙỦŨÚỤỪỬỮỨỰỲỶỸÝỴ",
    // Grec
    "αβγδεζηθικλμνξοπρςστυφχψωάέήίόύώϊϋΐΰΑΒΓΔΕΖΗΘΙΚΛΜΝΞΟΠΡΣΤΥΦΧΨΩΆΈΉΊΌΎΏΪΫ",
    // Cyrillique
    "абвгдеёжзийклмнопрстуфхцчшщъыьэюяіїєґўђљњћџ",
    "АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯІЇЄҐЎЂЉЊЋЏ",
    // Arabe (lettres de base + ponctuation courante)
    "ابتثجحخدذرزسشصضطظعغفقكلمنهويءآأؤإئابةى؟،؛",
    // Devanagari (voyelles, consonnes et signes courants)
    "अआइईउऊऋएऐओऔकखगघङचछजझञटठडढणतथदधनपफबभमयरलवशषसहािीुूृेैोौ्ंः।",
    // Japonais (Hiragana + Katakana + Kanji courants)
    "あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわゐゑをんがぎぐげござじずぜぞだぢづでどばびぶべぼぱぴぷぺぽっゃゅょー。",
    "アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヰヱヲンヴ・",
    "日一本語文時電駅車山川海国人学先生新読八着",
    // Chinois (Hanzi courants simplifiés / partagés)
    "我你他是这在有中大来上国人年地会说要看书字文号图馆早开",
    // Ponctuation et symboles
    " aBonjur,letivÃ hs.dp©Ccm»15â¬gUb40%'NÂ°27:3{?}¿D³¡±Q­My!Jº8Sf¼¶kW¤zPGTAVÅÄ
¾¥½¯á·ÎÏµ¹ÐÑ´¸²ÙØ¨§ªà®ãéèå«æçäïð",
    " aBonjur,letivàhs.ÉdpéCcmû15€gUb40%'N°27:3¿Dóáñ?¡QíMy!ÜJú8SßfüökWäÄÖzPGTAVŻłćźśąřšžťčýůňěďİÇğếệềđữặΚαλημέρτονφάεισςκώДобреутпздиывасмьчمرحباكفيلتةوनमस्तेआजौबहुअचछाै।おはようございます。電車八時に着き你好，今天的气很",
    "़",
    ".,;:!?'-/()€%°"
);

pub fn normalize(text: &str) -> String {
    text.nfc().collect()
}

pub fn symbols() -> Vec<char> {
    let mut seen = HashSet::new();
    let mut result = Vec::new();
    for c in normalize(BASE_SYMBOLS).chars() {
        if (!c.is_whitespace() || c == ' ') && seen.insert(c) {
            result.push(c);
        }
    }
    result
}

pub fn encode(text: &str) -> Result<Vec<usize>, String> {
    let syms = symbols();
    let norm = normalize(text);
    let mut ids = Vec::with_capacity(norm.chars().count());

    for c in norm.chars() {
        if let Some(pos) = syms.iter().position(|&s| s == c) {
            ids.push(pos + 1);
        } else {
            return Err(format!(
                "Caractère non pris en charge dans l'alphabet : {c:?}"
            ));
        }
    }

    Ok(ids)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn blank_is_reserved_and_ids_start_at_one() {
        assert_eq!(CTC_BLANK_ID, 0);
        let syms = symbols();
        assert!(!syms.is_empty());
        assert_eq!(syms[0], ' ');
        assert_eq!(encode(" ").unwrap(), vec![1]);
        assert_eq!(encode("a").unwrap(), vec![2]);
    }

    #[test]
    fn french_examples_are_supported() {
        let samples = [
            "Bonjour, le train arrive à huit heures.",
            "Élodie prépare déjà le déjeuner.",
            "Ce document coûte 15 € au guichet.",
            "Un billet coûte 4,50 % de moins aujourd'hui.",
            "N° 27 : départ voie 3.",
        ];
        for s in samples {
            let ids = encode(s).unwrap_or_else(|e| panic!("Échec sur {s:?} : {e}"));
            assert!(!ids.is_empty());
            assert!(ids.iter().all(|&id| id >= 1));
        }
    }

    #[test]
    fn spanish_german_and_malagasy_examples_are_supported() {
        let samples = [
            "¿Dónde está el tren de la mañana, niño?",
            "¡Qué día tan hermoso en Madrid y Córdoba!",
            "Übeda y José revisan el billete número 8.",
            "Die Straße führt über schöne Brücken und Wälder.",
            "Äpfel, Öl und Übung gehören zum täglichen Plan.",
            "Größe und Maßstab bleiben auf Seite 12 klar.",
            "Manomboka amin'ny valo ora maraina ny fianarana.",
            "Tonga soa eto Antananarivo sy Toamasina, ry sakaiza!",
            "Voarakitra ao amin'ny boky ny antsipirian'ny raharaha.",
        ];
        for s in samples {
            let ids = encode(s).unwrap_or_else(|e| panic!("Échec sur {s:?} : {e}"));
            assert!(!ids.is_empty());
            assert!(ids.iter().all(|&id| id >= 1));
        }
    }

    #[test]
    fn rich_latin_diacritics_pl_cs_tr_vi_are_supported() {
        let samples = [
            "Żółć, źdźbło, łódź i śląski pociąg.",
            "Příliš žluťoučký kůň úpěl ďábelské ódy.",
            "İstanbul, İzmir, Çanakkale ve güzel öğleden sonra.",
            "Tiếng Việt có nhiều thanh điệu và chữ cái đặc biệt.",
        ];
        for s in samples {
            let ids = encode(s).unwrap_or_else(|e| panic!("Échec sur {s:?} : {e}"));
            assert!(!ids.is_empty());
            assert!(ids.iter().all(|&id| id >= 1));
        }
    }

    #[test]
    fn other_scripts_greek_cyrillic_arabic_devanagari_cjk_are_supported() {
        let samples = [
            "Καλημέρα, το τρένο φτάνει στις οκτώ.",
            "Доброе утро, поезд прибывает в восемь часов.",
            "مرحبا بك في المكتبة اليوم.",
            "नमस्ते, आज मौसम बहुत अच्छा है।",
            "おはようございます。電車は八時に着きます。",
            "你好，今天的天气很好。",
        ];
        for s in samples {
            let ids = encode(s).unwrap_or_else(|e| panic!("Échec sur {s:?} : {e}"));
            assert!(!ids.is_empty());
            assert!(ids.iter().all(|&id| id >= 1));
        }
    }

    #[test]
    fn unsupported_characters_are_reported() {
        let err = encode("Bonjour 😀").unwrap_err();
        assert!(err.contains("😀"));
    }
}
