use std::ffi::c_void;
use std::fs::OpenOptions;
use std::os::windows::io::AsRawHandle;
use std::sync::atomic::{AtomicU32, Ordering};
use std::time::{Duration, Instant};

const HEADER: usize = 64 * 1024;
const PAYLOAD: usize = 64 * 1024 * 1024;
const TOTAL: usize = HEADER + PAYLOAD;
const WORDS: usize = PAYLOAD / 4;

#[link(name = "kernel32")]
unsafe extern "system" {
    fn CreateFileMappingW(
        file: *mut c_void,
        attributes: *mut c_void,
        protection: u32,
        high: u32,
        low: u32,
        name: *const u16
    ) -> *mut c_void;

    fn MapViewOfFile(
        mapping: *mut c_void,
        access: u32,
        offset_high: u32,
        offset_low: u32,
        length: usize
    ) -> *mut c_void;

    fn UnmapViewOfFile(address: *const c_void) -> i32;
    fn CloseHandle(handle: *mut c_void) -> i32;
}

fn wait_state(state: &AtomicU32, expected: u32) {
    let start = Instant::now();

    while state.load(Ordering::Acquire) != expected {
        assert!(
            start.elapsed() < Duration::from_secs(90),
            "Shared state timeout: expected {expected}"
        );
        std::thread::sleep(Duration::from_millis(1));
    }
}

fn main() {
    let path = std::env::args().nth(1)
        .expect("Shared region path required");

    let file = OpenOptions::new()
        .read(true)
        .write(true)
        .open(path)
        .expect("Open shared file");

    assert_eq!(file.metadata().unwrap().len(), TOTAL as u64);

    unsafe {

        let mapping = CreateFileMappingW(
            file.as_raw_handle(),
            std::ptr::null_mut(),
            0x04,
            0,
            0,
            std::ptr::null()
        );

        assert!(
            !mapping.is_null(),
            "CreateFileMapping failed: {}",
            std::io::Error::last_os_error()
        );

        let base = MapViewOfFile(
            mapping,
            0x06,
            0,
            0,
            TOTAL
        );

        assert!(
            !base.is_null(),
            "MapViewOfFile failed: {}",
            std::io::Error::last_os_error()
        );

        let state = &*(base as *const AtomicU32);

        let data = (base as *mut u8)
            .add(HEADER)
            .cast::<u32>();

        println!("WINDOWS SHARED MAPPING: PASS");
        println!("WINDOWS PAYLOAD ADDRESS: {data:p}");

        wait_state(state, 1);

        for round in 1..=8u32 {

            for i in 0..WORDS {
                data.add(i).write_volatile(
                    i as u32 ^ round.wrapping_mul(1234567)
                );
            }

            let begin = Instant::now();

            state.store(round * 2, Ordering::Release);

            wait_state(state, round * 2 + 1);

            let elapsed = begin.elapsed();

            for i in 0..WORDS {

                let expected =
                    (i as u32 ^ round.wrapping_mul(1234567))
                    ^ 0xA5A55A5A;

                let actual = data.add(i).read_volatile();

                assert_eq!(
                    actual, expected,
                    "GPU mismatch: round {round}, word {i}"
                );
            }

            println!(
                "WINDOWS ROUND {round}: PASS | \
                 BRIDGE {:.3} ms | ALL WORDS VERIFIED",
                elapsed.as_secs_f64() * 1000.0
            );
        }

        state.store(18, Ordering::Release);

        assert_ne!(UnmapViewOfFile(base), 0);
        assert_ne!(CloseHandle(mapping), 0);
    }

    println!("WINDOWS BRIDGE: 8/8 PASS");
}
