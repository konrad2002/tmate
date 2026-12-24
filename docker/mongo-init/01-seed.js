// Seed for a fresh local tMate database. The mongo image runs this once, when the data volume is empty.
// Field names match tmate-server/config/special_fields.json; the query id matches config/config.json.
// Login: admin / admin (change it in the client after the first login).

db = db.getSiblingDB("tmate");

const now = new Date();

const fields = [
    {name: "vorname", display_name: "Vorname", type: "string"},
    {name: "nachname", display_name: "Nachname", type: "string"},
    {name: "geburtsdatum", display_name: "Geburtsdatum", type: "date"},
    {name: "e_mail", display_name: "E-Mail", type: "email"},
    {name: "e_mail_eltern", display_name: "E-Mail Eltern", type: "email"},
    {name: "telefon", display_name: "Telefon", type: "phone_number"},
    {name: "strasse", display_name: "Straße", type: "string"},
    {name: "nummer", display_name: "Nr.", type: "string"},
    {name: "plz", display_name: "PLZ", type: "string"},
    {name: "wohnort", display_name: "Wohnort", type: "string"},
    {name: "familie", display_name: "Familie", type: "family"},
    {
        name: "trainingsgruppe", display_name: "Trainingsgruppe", type: "select",
        data: {options: {kader: "Kader", talente: "Talente", breitensport: "Breitensport"}}
    },
    {name: "aktiv", display_name: "Aktiv", type: "boolean"},
    {name: "attest_benoetigt", display_name: "Attest benötigt", type: "boolean"},
    {name: "attestdatum", display_name: "Attestdatum", type: "date"},
    {name: "courses", display_name: "Kurse", type: "courses"},
];

db.field.insertMany(fields.map((f, i) => ({
    nullable: true,
    ...f,
    position: i,
    created_at: now,
    modified_at: now,
})));

// default query from config/config.json
db.query.insertOne({
    _id: ObjectId("67bf21a1c22fb8af23cc48c5"),
    name: "Alle Mitglieder",
    filter: {},
    sort: {"data.nachname": 1},
    public: true,
    created_at: now,
    modified_at: now,
});

db.user.insertOne({
    username: "admin",
    email: "admin@example.org",
    first_name: "Local",
    last_name: "Admin",
    role: "admin",
    active: true,
    temp_password: false,
    logins: 0,
    // bcrypt("admin")
    password: "$2a$10$pLYuisOVfob6mCbTnCW6qO7mB2zu37sFHG6uzBQ/f07lk9SU.nMh2",
    permissions: {
        super_user: true,
        user_management: true,
        table_structure_management: true,
        course_management: true,
        form_management: true,
        email_address_management: true,
        email_address_usage: {},
        bypass_email_regex: true,
        query_management: true,
        member_admin: NumberInt(3),
        member: {},
    },
    created_at: now,
    modified_at: now,
});

// sample members, only example.org addresses so the attest routine cannot mail real people
const family = NumberLong(1735689600);
const members = [
    {
        vorname: "Max", nachname: "Mustermann", geburtsdatum: new Date("2012-04-03"),
        e_mail: "max@example.org", e_mail_eltern: "eltern.mustermann@example.org",
        strasse: "Badstraße", nummer: "1", plz: "09456", wohnort: "Annaberg-Buchholz",
        familie: family, trainingsgruppe: "talente", aktiv: true,
        attest_benoetigt: true, attestdatum: new Date("2026-03-01"), courses: [],
    },
    {
        vorname: "Erika", nachname: "Mustermann", geburtsdatum: new Date("2014-09-17"),
        e_mail: "erika@example.org", e_mail_eltern: "eltern.mustermann@example.org",
        strasse: "Badstraße", nummer: "1", plz: "09456", wohnort: "Annaberg-Buchholz",
        familie: family, trainingsgruppe: "breitensport", aktiv: true,
        attest_benoetigt: false, courses: [],
    },
    {
        vorname: "Jonas", nachname: "Beispiel", geburtsdatum: new Date("2008-01-22"),
        e_mail: "jonas@example.org", telefon: "+49 3733 000000",
        strasse: "Am Hallenbad", nummer: "7", plz: "09405", wohnort: "Zschopau",
        trainingsgruppe: "kader", aktiv: true,
        attest_benoetigt: true, attestdatum: new Date("2027-06-30"), courses: [],
    },
];

db.member.insertMany(members.map(data => ({data, created_at: now, modified_at: now})));

print("tmate seed: " + fields.length + " fields, 1 query, 1 user, " + members.length + " members");
