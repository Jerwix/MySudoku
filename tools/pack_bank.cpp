// Construieste assets/puzzles.bin din fisierele Sudoku Exchange Puzzle Bank.
//   g++ -O3 -std=c++20 tools/pack_bank.cpp -o pack_bank
//   pack_bank <folder cu easy.txt...> <puzzles.bin> <sample.txt> <numar per dificultate>
//
// Antet (28 bytes, little-endian): "SDKB", versiune u8, bytes/record u8, rezervat u16,
//                                  total u32, numar per dificultate 4 x u32
// Record (26 bytes): 0-19 sudoku (dificultatea in cei 4 biti de sus ai byte-ului 19),
//                    20-23 id u32, 24 nota x 10, 25 CRC-8 (poly 0x07) peste 0-24
// ID-ul este pozitia in fisier. Puzzle-urile noi se adauga DOAR la final.
#include "sudoku_codec.hpp"
#include <cstdio>
#include <fstream>
#include <iostream>
#include <string>
#include <unordered_set>

struct Item { Grid g; uint8_t rating; };

uint8_t crc8(const uint8_t* p, int n) {
    uint8_t c = 0;
    while (n--) { c ^= *p++; for (int i = 0; i < 8; ++i) c = uint8_t(c & 0x80 ? c << 1 ^ 7 : c << 1); }
    return c;
}
std::string str(const Grid& g) { std::string s; for (auto d : g) s += char('0' + d); return s; }
Grid grid(const char* s) { Grid g; for (int i = 0; i < 81; ++i) g[i] = uint8_t(s[i] - '0'); return g; }
void die(const std::string& m) { std::cerr << "EROARE: " << m << "\n"; std::exit(1); }

void selfTest() {
    const char* t[3][2] = {
        {"530070000600195000098000060800060003400803001700020006060000280000419005000080079", "1372188A9832A2309C9023B381D26527024AD605"},
        {"800000000003600000070090200050007000000045700000100030001000068008500010090000400", "84C40C11C101112530 00BD6EFCC2A9F632ED8909"},
        {"000000010400000000020000000000050407008000300001090000300400200050100000000806000", "2840918442A402208002BE5FFF9BCA755E690C08"}};
    for (auto& e : t) {
        std::string hex; for (const char* p = e[1]; *p; ++p) if (*p != ' ') hex += *p;
        Bytes b = pack(grid(e[0]));
        for (int i = 0; i < 20; ++i) if (b[i] != std::stoi(hex.substr(2 * i, 2), nullptr, 16)) die("exemplele din ghid nu corespund");
        if (unpack(b) != grid(e[0])) die("unpack");
    }
}

int main(int argc, char** argv) {
    if (argc != 5) die("argumente");
    selfTest();
    const uint32_t per = uint32_t(std::stoul(argv[4]));
    const char* names[4] = {"easy", "medium", "hard", "diabolical"};
    std::vector<Item> items[4];
    std::unordered_set<std::string> seen;
    int rejected = 0;
    for (int d = 0; d < 4; ++d) {
        std::ifstream in(std::string(argv[1]) + "/" + names[d] + ".txt");
        std::string hash, p; double r;
        while (items[d].size() < per && in >> hash >> p >> r) {
            if (p.size() != 81 || p.find_first_not_of("0123456789") != std::string::npos) { ++rejected; continue; }
            Grid g = grid(p.c_str());
            if (countSolutions(g) != 1 || !seen.insert(p).second) { ++rejected; continue; }
            items[d].push_back({g, uint8_t(r * 10 + 0.5)});
        }
        if (items[d].size() < per) die("prea putine puzzle-uri");
    }
    std::vector<uint8_t> out{'S', 'D', 'K', 'B', 1, 26, 0, 0};
    auto u32 = [&](uint32_t v) { for (int i = 0; i < 4; ++i) out.push_back(uint8_t(v >> 8 * i)); };
    u32(per * 4); for (int d = 0; d < 4; ++d) u32(per);
    std::ofstream sample(argv[3], std::ios::binary);
    // Dificultatile alterneaza, ca aplicatia sa gaseasca imediat un puzzle de orice nivel.
    for (uint32_t id = 0; id < per * 4; ++id) {
        const Item& it = items[id % 4][id / 4];
        Bytes b = pack(it.g);
        if (unpack(b) != it.g) die("puzzle-ul nu se reface identic");
        if (b[19] >> 4) die("bitii liberi nu sunt liberi");
        size_t at = out.size();
        out.insert(out.end(), b.begin(), b.end());
        out[at + 19] |= uint8_t((id % 4) << 4);
        u32(id); out.push_back(it.rating); out.push_back(crc8(&out[at], 25));
        if (id % 101 == 0) { Grid s; solve(it.g, s); sample << id << ' ' << id % 4 << ' ' << int(it.rating) << ' ' << str(it.g) << ' ' << str(s) << '\n'; }
    }
    std::ofstream(argv[2], std::ios::binary).write(reinterpret_cast<char*>(out.data()), std::streamsize(out.size()));
    std::cout << per * 4 << " puzzle-uri, " << out.size() << " bytes, respinse " << rejected << "\n";
}
