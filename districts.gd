extends RefCounted

# Shehar ke ilaqe: har ilaqa 37x37 block (2.4 km), apne naam aur andaaz ke saath.
# Naam sirf pehchan ke liye hain, asal naqshe wali jagah par nahi.

const SIZE := 37.0
enum { BAZAAR, TOWERS, HOUSES, INDUSTRY, MIXED, GARDENS }
const LABEL := ["Bazaar", "Unchi imaratein", "Rihaishi mohalla", "Sanati ilaqa", "Shehri ilaqa", "Baghat"]

# tarteeb cities.gd wali; pehla naam shehar ka markaz
const NAMES := [
    ["Saddar", "Clifton", "Defence", "Lyari", "Korangi", "Gulshan", "Nazimabad", "Malir", "Landhi", "Orangi", "SITE", "Kemari", "Jauhar", "North Karachi", "Liaquatabad", "Garden", "Kharadar", "Boat Basin", "Surjani", "Baldia", "Shah Faisal", "PECHS", "Federal B Area", "Scheme 33", "Bahadurabad"],
    ["Anarkali", "Gulberg", "Model Town", "Johar Town", "Ichhra", "Shalimar", "Androon Shehar", "DHA", "Samanabad", "Township", "Mughalpura", "Garhi Shahu", "Shadman", "Iqbal Town", "Wapda Town", "Cantt", "Badami Bagh", "Sabzazar", "Faisal Town", "Garden Town", "Harbanspura", "Kot Lakhpat", "Mozang", "Ravi Road", "Valencia"],
    ["Blue Area", "F-6", "F-7", "F-8", "F-10", "F-11", "G-6", "G-7", "G-8", "G-9", "G-10", "G-11", "I-8", "I-9", "I-10", "E-7", "E-11", "H-8", "H-9", "Bani Gala", "Bhara Kahu", "Tarlai", "Sector D-12", "Shah Allah Ditta", "Saidpur"],
    ["Qissa Khwani", "Hayatabad", "Saddar", "University Town", "Gulbahar", "Hashtnagri", "Kohati", "Yakatoot", "Faqirabad", "Tehkal", "Dalazak", "Warsak Road", "Ring Road", "Karkhano", "Nauthia", "Lahori Gate", "Ganj", "Regi", "Charsadda Road", "Kakshal", "Sikandar Town", "Gulberg", "Civil Lines", "Abdara", "Board Bazaar"],
    ["Liaquat Bazaar", "Jinnah Road", "Satellite Town", "Sariab", "Brewery", "Hazara Town", "Mari Abad", "Cantt", "Samungli", "Airport Road", "Joint Road", "Zarghoon Road", "Alamdar Road", "Pashtoonabad", "Kharotabad", "Nawa Killi", "Sirki Road", "Double Road", "Sabzal", "Hanna", "Kirani", "Poodgali", "Gawalmandi", "Toghi Road", "Kuchlak"],
    ["Ghanta Ghar", "Hussain Agahi", "Cantt", "Gulgasht", "Shah Rukn-e-Alam", "Mumtazabad", "Bosan Road", "New Multan", "Daulat Gate", "Delhi Gate", "Haram Gate", "Lohari Gate", "Pak Gate", "Shah Shams", "Vehari Road", "Qadirpur", "Sher Shah", "Industrial Estate", "Suraj Miani", "Nawan Shehr", "Buch Villas", "Chowk Kumharan", "Makhdoom Rashid", "Garden Town", "Shalimar"],
]


# block (markaz se ginti) -> ilaqe ka number 0..24, markaz 0
static func zone(bi: int, bj: int) -> int:
    var zx := clampi(int(floorf(bi / SIZE + 0.5)), -2, 2)
    var zz := clampi(int(floorf(bj / SIZE + 0.5)), -2, 2)
    var k := (zz + 2) * 5 + (zx + 2)
    if k == 12:
        return 0
    return 12 if k == 0 else k


static func kind(city: int, z: int) -> int:
    if z == 0:
        return BAZAAR
    return [HOUSES, TOWERS, BAZAAR, MIXED, INDUSTRY, HOUSES, GARDENS, MIXED][(z * 3 + city) % 8]


static func title(city: int, z: int) -> String:
    return "%s (%s)" % [NAMES[city][z], LABEL[kind(city, z)]]
