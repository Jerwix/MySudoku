// Extras neschimbat din sudoku-20-bytes.md (sectiunile 2 si 4-8). Solverul vine din sudoku_solver.hpp.
#pragma once
#include "../sudoku_solver.hpp"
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

const uint8_t TR[10] = {0, 1, 4, 7, 2, 5, 8, 3, 6, 9};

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

