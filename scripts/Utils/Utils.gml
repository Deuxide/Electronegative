
// the porbability generator for the rarity
function rarity_probability(x) {
    if (x <= 5.94737) {
        return -((x - 1) * (x - 1)) / (104 + ((1 + sqrt(5)) / 2)) + 0.9;
    }

    return ((x - 20) * (x - 20)) / 300 + 0.01;
}