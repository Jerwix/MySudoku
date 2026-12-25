# Sudoku nerezolvat în 20 bytes: ghid de implementare

Orice sudoku 9×9 care are soluție se salvează în exact 20 bytes și se reconstruiește identic. Codul de mai jos este C++20 și merge copiat bucată cu bucată, în ordinea din document.

## 1. Ideea

Nu salvăm cifrele vizibile. Salvăm **soluția** și **masca** (care celule sunt vizibile). Soluția se descompune în patru numere:

| Parte | Ce descrie | Valori posibile | Cum se calculează |
|---|---|---|---|
| A | careul din stânga sus | 9! = 362.880 | cod Lehmer |
| B | celelalte două careuri de sus | 56 × 6⁶ = 2.612.736 | listă de 56 + 6 ordini |
| C | celelalte două careuri din stânga | 2.612.736 | la fel ca B, pe grila transpusă |
| D | ultimele patru careuri (6×6 celule) | cel mult 11.664 | generare și numărare |
| masca | 1 = vizibil, 0 = gol | 2⁸¹ | câte un bit pe celulă |

Totalul ocupă 155,6 biți din cei 160 disponibili.

```
Careuri:   A B B
           C D D
           C D D
```

**Encodare:** rezolvă → redenumește cifrele → A, B, C, D → împachetează → adaugă masca.
**Decodare:** aceiași pași, în ordine inversă.

## 2. Tipuri și numărul mare

Numărul final are până la 156 de biți, deci nu încape în `uint64_t` sau `__int128`. Îl ținem direct în cei 20 bytes, cu cel mai puțin semnificativ primul. Sunt necesare doar două operații.

```cpp
#include <algorithm>
#include <array>
#include <bit>
#include <cstdint>
#include <stdexcept>
#include <vector>

using Grid  = std::array<uint8_t, 81>;   // pe rânduri, 0 = celulă goală
using Bytes = std::array<uint8_t, 20>;

// x = x * m + add
void mulAdd(Bytes& x, uint32_t m, uint32_t add) {
    uint64_t carry = add;
    for (auto& b : x) { carry += uint64_t(b) * m; b = uint8_t(carry); carry >>= 8; }
}
// x = x / d, returnează restul
uint32_t divMod(Bytes& x, uint32_t d) {
    uint64_t rest = 0;
    for (int i = 19; i >= 0; --i) {
        rest = (rest << 8) | x[i];
        x[i] = uint8_t(rest / d);
        rest %= d;
    }
    return uint32_t(rest);
}
```

## 3. Solverul

Ai nevoie de o funcție care găsește o soluție. Dacă aplicația ta are deja una, folosește-o pe aceea. Este apelată doar la encodare.

```cpp
bool solve(const Grid& puzzle, Grid& solution);   // false dacă nu există soluție
```

## 4. Partea A: primul careu

Citește primul careu ca un șir de 9 cifre. A este poziția lui în lista tuturor ordonărilor cifrelor 1–9.

```cpp
uint32_t rankPerm(const int* p) {                 // p = 9 cifre distincte
    uint32_t x = 0;
    for (int i = 0; i < 9; ++i) {
        int smaller = 0;
        for (int j = i + 1; j < 9; ++j) smaller += p[j] < p[i];
        x = x * (9 - i) + smaller;                // același rezultat ca suma cu factoriale
    }
    return x;
}
void unrankPerm(uint32_t x, int* p) {
    int d[9];
    for (int i = 8; i >= 0; --i) { d[i] = x % (9 - i); x /= (9 - i); }
    std::vector<int> left{1, 2, 3, 4, 5, 6, 7, 8, 9};
    for (int i = 0; i < 9; ++i) { p[i] = left[d[i]]; left.erase(left.begin() + d[i]); }
}
```

**Redenumirea.** Prima cifră din careu devine 1, a doua devine 2 și așa mai departe, în toată grila. După redenumire, primul careu este mereu `123 / 456 / 789`. De aici încolo se lucrează numai cu cifrele redenumite.

## 5. Părțile B și C: careurile vecine

Ambele folosesc aceeași funcție. Intrarea este un tablou de 3 rânduri × 6 celule.

**Lista de 56.** Pentru fiecare rând alegem ce 3 cifre intră în primul dintre cele două careuri. Restul merg automat în al doilea. O mulțime de cifre este o mască de biți: cifra `d` are bitul `d-1`.

```cpp
using Side = std::array<std::array<uint8_t, 6>, 3>;
using Sets = std::array<uint16_t, 3>;

const std::vector<Sets>& sets56() {
    static const std::vector<Sets> list = [] {
        std::vector<Sets> v;
        for (unsigned a = 0; a < 512; ++a)
            for (unsigned b = 0; b < 512; ++b) {
                unsigned c = 511 & ~(a | b);
                if (std::popcount(a) == 3 && std::popcount(b) == 3 && !(a & b) &&
                    !(a & 7) && !(b & 56) && !(c & 448))      // rândul are deja 123 / 456 / 789
                    v.push_back({uint16_t(a), uint16_t(b), uint16_t(c)});
            }
        return v;                                             // exact 56, deja sortate
    }();
    return list;
}
```

**Cele 6 ordini.** Fiecare grup de 3 celule are o ordine de la 0 (crescător) la 5 (descrescător). Grupurile se citesc de la stânga la dreapta, apoi pe rândul următor.

```cpp
const int ORD[6][3] = {{0,1,2},{0,2,1},{1,0,2},{1,2,0},{2,0,1},{2,1,0}};

uint32_t rankSide(const Side& s) {
    Sets key{};
    for (int r = 0; r < 3; ++r)
        for (int i = 0; i < 3; ++i) key[r] |= uint16_t(1u << (s[r][i] - 1));
    const auto& list = sets56();
    uint32_t x = uint32_t(std::lower_bound(list.begin(), list.end(), key) - list.begin());
    for (int r = 0; r < 3; ++r)
        for (int h = 0; h < 6; h += 3) {
            int a = s[r][h], b = s[r][h + 1], c = s[r][h + 2];
            x = x * 6 + 2 * ((a > b) + (a > c)) + (b > c);
        }
    return x;                                                 // 0 .. 2.612.735
}
Side unrankSide(uint32_t x) {
    int o[6];
    for (int i = 5; i >= 0; --i) { o[i] = x % 6; x /= 6; }
    const Sets& key = sets56().at(x);
    Side s{};
    for (int r = 0; r < 3; ++r)
        for (int h = 0; h < 2; ++h) {
            unsigned own = 7u << (3 * r);                     // cifrele rândului din primul careu
            unsigned m = h == 0 ? key[r] : 511u & ~(key[r] | own);
            int d[3];
            for (int& q : d) { q = std::countr_zero(m) + 1; m &= m - 1; }
            for (int i = 0; i < 3; ++i) s[r][3 * h + i] = uint8_t(d[ORD[o[2 * r + h]][i]]);
        }
    return s;
}
```

**Doar pentru C:** coloanele devin rânduri. După transpunere, primul careu ar fi `147 / 258 / 369`, deci cifrele se mai redenumesc o dată cu tabelul `TR`. Tabelul este propriul său invers, așa că se folosește la fel și la decodare.

```cpp
const uint8_t TR[10] = {0, 1, 4, 7, 2, 5, 8, 3, 6, 9};
```

## 6. Partea D: ultimele patru careuri

Se generează toate completările legale ale celor 36 de celule, rând cu rând, cu cifrele încercate crescător. D este numărul completării corecte, începând de la 0.

Completările respectă doar careurile A, B și C. **Nu folosi cifrele vizibile din puzzle**, pentru că decoderul nu le cunoaște în acest moment.

```cpp
using Corner = std::array<uint8_t, 36>;

struct CornerWalk {
    uint16_t row[6]{}, col[6]{}, box[4]{};
    Corner v{};
    uint32_t count = 0;

    // g = grila redenumită; sunt citite doar careurile A, B și C
    explicit CornerWalk(const Grid& g) {
        for (int i = 0; i < 6; ++i)
            for (int k = 0; k < 3; ++k) {
                row[i] |= uint16_t(1u << (g[(i + 3) * 9 + k] - 1));
                col[i] |= uint16_t(1u << (g[k * 9 + i + 3] - 1));
            }
    }
    // stop(v, index) returnează true când am găsit ce căutam
    template <class F> bool run(F&& stop, int k = 0) {
        if (k == 36) return stop(v, count++);
        int r = k / 6, c = k % 6, b = r / 3 * 2 + c / 3;
        for (unsigned m = 511u & ~(row[r] | col[c] | box[b]); m; m &= m - 1) {
            uint16_t bit = uint16_t(m & (0u - m));
            v[k] = uint8_t(std::countr_zero(bit) + 1);
            row[r] |= bit; col[c] |= bit; box[b] |= bit;
            bool found = run(stop, k + 1);
            row[r] ^= bit; col[c] ^= bit; box[b] ^= bit;
            if (found) return true;
        }
        return false;
    }
};
```

## 7. Encodarea

```cpp
constexpr uint32_t N_SIDE = 2612736, N_CORNER = 11664, N_PERM = 362880;

Bytes pack(const Grid& puzzle) {
    Grid s;
    if (!solve(puzzle, s)) throw std::invalid_argument("sudoku fara solutie");

    int first[9]; uint8_t name[10]{};
    for (int i = 0; i < 9; ++i) { first[i] = s[i / 3 * 9 + i % 3]; name[first[i]] = uint8_t(i + 1); }
    Grid g;
    for (int i = 0; i < 81; ++i) g[i] = name[s[i]];           // redenumire

    Side top, left; Corner target;
    for (int r = 0; r < 3; ++r)
        for (int i = 0; i < 6; ++i) {
            top[r][i]  = g[r * 9 + 3 + i];
            left[r][i] = TR[g[(3 + i) * 9 + r]];              // transpus
        }
    for (int k = 0; k < 36; ++k) target[k] = g[(3 + k / 6) * 9 + 3 + k % 6];

    uint32_t D = 0;
    CornerWalk(g).run([&](const Corner& v, uint32_t i) { D = i; return v == target; });

    Bytes x{};
    mulAdd(x, N_PERM, rankPerm(first));                       // A
    mulAdd(x, N_SIDE, rankSide(top));                         // B
    mulAdd(x, N_SIDE, rankSide(left));                        // C
    mulAdd(x, N_CORNER, D);                                   // D
    for (int i = 0; i < 81; ++i) mulAdd(x, 2, puzzle[i] != 0); // masca
    return x;
}
```

## 8. Decodarea

```cpp
Grid unpack(Bytes x) {
    std::array<bool, 81> visible;
    for (int i = 80; i >= 0; --i) visible[i] = divMod(x, 2);
    uint32_t D = divMod(x, N_CORNER), C = divMod(x, N_SIDE), B = divMod(x, N_SIDE), A = divMod(x, N_PERM);

    Grid g{};
    Side top = unrankSide(B), left = unrankSide(C);
    for (int r = 0; r < 3; ++r) {
        for (int c = 0; c < 3; ++c) g[r * 9 + c] = uint8_t(r * 3 + c + 1);
        for (int i = 0; i < 6; ++i) {
            g[r * 9 + 3 + i]   = top[r][i];
            g[(3 + i) * 9 + r] = TR[left[r][i]];
        }
    }
    bool ok = CornerWalk(g).run([&](const Corner& v, uint32_t i) {
        if (i != D) return false;
        for (int k = 0; k < 36; ++k) g[(3 + k / 6) * 9 + 3 + k % 6] = v[k];
        return true;
    });
    if (!ok) throw std::runtime_error("date corupte");

    int first[9];
    unrankPerm(A, first);
    for (int i = 0; i < 81; ++i) g[i] = visible[i] ? uint8_t(first[g[i] - 1]) : 0;
    return g;
}
```

## 9. Date de test

Verifică întâi valorile intermediare pentru primul exemplu, apoi bytes-ii pentru toate.

**Exemplul 1**

```
puzzle  530070000600195000098000060800060003400803001700020006060000280000419005000080079
soluție 534678912672195348198342567859761423426853791713924856961537284287419635345286179
A = 173095   B = 1313496   C = 1955943   D = 1185
bytes   13 72 18 8A 98 32 A2 30 9C 90 23 B3 81 D2 65 27 02 4A D6 05
```

**Exemplul 2**

```
puzzle  800000000003600000070090200050007000000045700000100030001000068008500010090000400
soluție 812753649943682175675491283154237896369845721287169534521974368438526917796318452
A = 282867   B = 2503472   C = 947284   D = 1054
bytes   84 C4 0C 11 C1 01 11 25 30 00 BD 6E FC C2 A9 F6 32 ED 89 09
```

**Exemplul 3 (17 cifre)**

```
puzzle  000000010400000000020000000000050407008000300001090000300400200050100000000806000
soluție 693784512487512936125963874932651487568247391741398625319475268856129743274836159
A = 238674   B = 45051   C = 2160070   D = 639
bytes   28 40 91 84 42 A4 02 20 80 02 BE 5F FF 9B CA 75 5E 69 0C 08
```

La final, testul cel mai important: `unpack(pack(p)) == p` pentru câteva mii de puzzle-uri.

## 10. La ce să fii atent

- **Ordinea trebuie să rămână fixă.** Dacă schimbi sortarea listei de 56, ordinea celulelor sau ordinea cifrelor din D, datele salvate anterior nu se mai pot citi.
- **Pune un număr de versiune** în fișier sau în baza de date, separat de cei 20 bytes, ca să poți schimba formatul mai târziu.
- **Puzzle fără soluție:** nu poate fi salvat, iar `pack` aruncă o excepție.
- **Puzzle cu mai multe soluții:** se salvează și se reface corect, dar bytes-ii depind de soluția găsită de solver. Nu îi folosi ca identificator unic pentru astfel de puzzle-uri.
- **Progresul jucătorului** (cifre completate, notițe) nu este inclus. Salvează-l separat.
- **Nu există detecție de erori.** Un bit greșit dă de obicei un alt sudoku, fără vreun mesaj. Adaugă un checksum dacă ai nevoie.
- **Viteză:** partea D este cea mai lentă, dar are cel mult 11.664 de completări. Într-un test cu 3.000 de puzzle-uri, encodarea a durat în medie 0,88 ms, iar decodarea 0,95 ms.
- **Limita:** în 19 bytes nu încap toate puzzle-urile cu soluție unică. Sunt aproximativ 2^152,06 (estimare prin eșantionare), iar 19 bytes au doar 2^152 de valori.
