        // 3r1 V36: bounded live shadow routing.
        // Never suppress the original D3D12 dispatch.
        #[cfg(all(feature = "diagnostics", target_os = "windows"))]
        {
            if p.stages.first().map(|s| s.shader.hash.as_str())
                == Some("811d22a5c9d794db")
            {
                use std::ffi::{c_char, c_void, CString};
                use std::sync::OnceLock;
                use std::sync::atomic::{AtomicUsize, Ordering};

                static JOBS: AtomicUsize = AtomicUsize::new(0);

                type Start = unsafe extern "system" fn(
                    *const c_char,
                    *const c_char,
                    *const c_char,
                ) -> i32;

                static BRIDGE: OnceLock<Option<Start>> =
                    OnceLock::new();

                if let Ok(service) = std::env::var("N36_SERVICE") {

                    let index = JOBS.fetch_add(1, Ordering::Relaxed);

                    if index < 12 {

                        let start = BRIDGE.get_or_init(|| {

                            #[link(name = "kernel32")]
                            unsafe extern "system" {
                                fn LoadLibraryW(
                                    name: *const u16
                                ) -> *mut c_void;

                                fn GetProcAddress(
                                    module: *mut c_void,
                                    name: *const c_char
                                ) -> *mut c_void;
                            }

                            let name: Vec<u16> =
                                "n34bridge.dll\0"
                                .encode_utf16()
                                .collect();

                            unsafe {

                                let module =
                                    LoadLibraryW(name.as_ptr());

                                if module.is_null() {
                                    return None;
                                }

                                let address = GetProcAddress(
                                    module,
                                    b"N34Start\0".as_ptr().cast(),
                                );

                                if address.is_null() {
                                    return None;
                                }

                                Some(std::mem::transmute::<
                                    *mut c_void,
                                    Start
                                >(address))
                            }
                        });

                        if let Some(start) = start {

                            let details = self.op_text(
                                format!("dispatch {x}x{y}x{z}"),
                                true,
                            );

                            let record = format!(
                                "shader=811d22a5c9d794db \
                                 groups={x},{y},{z} \
                                 job={index} | {details}"
                            );

                            if let (Ok(record), Ok(service)) = (
                                CString::new(record),
                                CString::new(service)
                            ) {

                                let ok = unsafe {
                                    start(
                                        b"live-contract-v36\0"
                                            .as_ptr().cast(),
                                        record.as_ptr(),
                                        service.as_ptr(),
                                    )
                                };

                                eprintln!(
                                    "N36 LIVE ROUTE job={} status={}",
                                    index, ok
                                );
                            }

                        } else {

                            eprintln!(
                                "N36 NATIVE BRIDGE UNAVAILABLE"
                            );
                        }
                    }
                }
            }
        }
