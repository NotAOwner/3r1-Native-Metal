// 3r1: index immutable resource metadata, not GPU state.
fn binding_entry_index<const N: usize>(
    entries: impl Iterator<Item = (u32, usize)>,
) -> [usize; N] {
    let mut out = [usize::MAX; N];
    for (slot, index) in entries {
        if let Some(at) = out.get_mut(slot as usize) {
            if *at == usize::MAX {
                *at = index;
            }
        }
    }
    out
}

#[cfg(test)]
mod binding_index_tests {
    use super::binding_entry_index;

    #[test]
    fn first_entry_wins_and_holes_are_preserved() {
        let entries = [(0, 7), (3, 5), (3, 2), (127, 9), (128, 4)];
        let map = binding_entry_index::<128>(entries.into_iter());

        for k in 0..128 {
            let expected = entries.iter()
                .find(|(slot, _)| *slot == k as u32)
                .map_or(usize::MAX, |(_, index)| *index);

            assert_eq!(map[k], expected);
        }
    }

    #[test]
    fn empty_table_has_no_entries() {
        assert_eq!(
            binding_entry_index::<128>(std::iter::empty()),
            [usize::MAX; 128]
        );
    }

    #[test]
    fn indexed_lookup_matches_linear_search() {
        for seed in 0..256usize {
            let entries: Vec<(u32, usize)> = (0..48)
                .map(|i| (((i * 17 + seed * 31) % 160) as u32, i))
                .collect();

            let map = binding_entry_index::<128>(
                entries.iter().copied()
            );

            for k in 0..128 {
                let expected = entries.iter()
                    .find(|(slot, _)| *slot == k as u32)
                    .map_or(usize::MAX, |(_, index)| *index);

                assert_eq!(map[k], expected);
            }
        }
    }
}

