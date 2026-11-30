int count_multiples(int limit, int step)
{
    int count = 0;
    int i = 0;
    while (i < limit) {
        if (i % step == 0)
            count++;
        i++;
    }
    return count;
}
