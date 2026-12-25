// sudoku_solver.hpp - solver de sudoku 9x9, C++20, fara dependinte.
// Grila: 81 de celule pe randuri, 0 = celula goala.
//
//   solve(puzzle, solution)      -> true daca exista solutie; o scrie in solution
//   countSolutions(puzzle, 2)    -> 0 = fara solutie, 1 = solutie unica, 2 = mai multe
#pragma once
#include <array>
#include <bit>
#include <cstdint>

using Grid = std::array<uint8_t, 81>;

class SudokuSolver {
public:
    // Se opreste dupa ce gaseste `limit` solutii. Prima solutie ramane in `first`.
    int run(const Grid& puzzle, int limit) {
        for (int c = 0; c < 81; ++c)
            if (puzzle[c] && (puzzle[c] > 9 || !(candidates(c) & bitOf(puzzle[c])))) return 0;  // conflict
            else if (puzzle[c]) place(c, puzzle[c]);
        limit_ = limit;
        search();
        return found_;
    }
    Grid first{};

private:
    // Bitul d-1 este 1 daca cifra d apare deja in randul / coloana / careul respectiv.
    uint16_t row_[9]{}, col_[9]{}, box_[9]{};
    Grid g_{};
    int limit_ = 1, found_ = 0;

    static unsigned bitOf(int d) { return 1u << (d - 1); }
    static int boxOf(int c) { return c / 27 * 3 + c % 9 / 3; }
    unsigned candidates(int c) const { return 511u & ~(row_[c / 9] | col_[c % 9] | box_[boxOf(c)]); }

    void toggle(int c, unsigned bit) {
        row_[c / 9] ^= uint16_t(bit); col_[c % 9] ^= uint16_t(bit); box_[boxOf(c)] ^= uint16_t(bit);
    }
    void place(int c, int d) { g_[c] = uint8_t(d); toggle(c, bitOf(d)); }
    void remove(int c) { toggle(c, bitOf(g_[c])); g_[c] = 0; }

    void search() {
        // Alege celula goala cu cele mai putine cifre posibile.
        int cell = -1, fewest = 10;
        unsigned options = 0;
        for (int c = 0; c < 81; ++c) {
            if (g_[c]) continue;
            unsigned m = candidates(c);
            int n = std::popcount(m);
            if (n < fewest) { fewest = n; cell = c; options = m; }
            if (n <= 1) break;
        }
        if (cell < 0) {                       // nicio celula goala: solutie completa
            if (found_++ == 0) first = g_;
            return;
        }
        // Incearca fiecare cifra posibila; daca se blocheaza, revine si incearca urmatoarea.
        for (; options && found_ < limit_; options &= options - 1) {
            place(cell, std::countr_zero(options) + 1);
            search();
            remove(cell);
        }
    }
};

inline bool solve(const Grid& puzzle, Grid& solution) {
    SudokuSolver s;
    if (s.run(puzzle, 1) == 0) return false;
    solution = s.first;
    return true;
}

inline int countSolutions(const Grid& puzzle, int limit = 2) {
    return SudokuSolver().run(puzzle, limit);
}
