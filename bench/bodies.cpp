// The same work in C++, with the checksum that says it was the same.
#include <cstdint>
#include <cstdio>
#include <vector>

struct Body {
    float x, y, z, dx, dy, dz;
    int32_t health, rest;
};

static Body spawned(int seed) {
    return {(float)(seed % 1024),
            (float)(seed * 7 % 1024),
            (float)(seed % 64),
            (float)(seed % 33 - 16),
            (float)(seed % 29 - 14),
            (float)(seed % 8),
            2 + seed % 8,
            0};
}

static void stepped(std::vector<Body> &world,
                    const std::vector<std::vector<uint8_t>> &tiles) {
    for (Body &one : world) {
        one.dz -= 0.5f;
        one.x += one.dx * 0.0625f;
        one.y += one.dy * 0.0625f;
        one.z += one.dz * 0.0625f;
        if (one.x < 0.0f || one.x >= 1024.0f) {
            one.x -= one.dx * 0.0625f;
            one.dx = -one.dx;
        }
        if (one.y < 0.0f || one.y >= 1024.0f) {
            one.y -= one.dy * 0.0625f;
            one.dy = -one.dy;
        }
        if (one.z < 0.0f) {
            one.z = 0.0f;
            one.dz = -one.dz;
            one.health -= 1;
        }
        uint8_t tile =
            tiles[(size_t)(one.y * 0.0625f)][(size_t)(one.x * 0.0625f)];
        if (one.rest > 0) {
            one.rest -= 1;
        } else if (tile == 1) {
            one.health -= 3;
            one.rest = 16;
        } else if (tile == 2) {
            one.health += 2;
            one.rest = 8;
        }
    }
}

// The last body takes the place of a dead one, so what is left stays in a run.
static void buried(std::vector<Body> &world) {
    size_t at = 0;
    while (at < world.size()) {
        if (world[at].health <= 0) {
            world[at] = world.back();
            world.pop_back();
        } else {
            at++;
        }
    }
}

int main() {
    const size_t many = 4000;
    const int rounds = 250;
    std::vector<std::vector<uint8_t>> tiles;
    for (int y = 0; y < 64; y++) {
        std::vector<uint8_t> row;
        for (int x = 0; x < 64; x++) {
            row.push_back((uint8_t)((x * 5 + y * 3) % 7));
        }
        tiles.push_back(row);
    }
    std::vector<Body> world;
    int made = 0;
    for (int turn = 0; turn < rounds; turn++) {
        while (world.size() < many) {
            world.push_back(spawned(made * 37 % 65536));
            made++;
        }
        stepped(world, tiles);
        buried(world);
    }
    double places = 0.0;
    int healths = 0;
    for (const Body &one : world) {
        places += (double)one.x + (double)one.y + (double)one.z;
        healths += one.health;
    }
    printf("bodies %d %zu %d %.0f\n", made, world.size(), healths,
           places * 512.0);
    return 0;
}
