//! Legacy geometry stream semantics.
//! One stream state per geometry invocation.
//! Unsupported messages fail explicitly.

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub(crate) enum Event {
    Emit,
    Cut,
    EmitCut,
    Done,
}

pub(crate) fn fields(
    imm: u16
) -> (u16, u16, u16) {
    (imm & 15, (imm >> 4) & 7, (imm >> 8) & 3)
}

pub(crate) fn decode_event(
    imm: u16
) -> Result<Event, &'static str> {
    let (msg, op, stream) = fields(imm);

    if stream != 0 || imm & 0xFC80 != 0 {
        return Err("unsupported geometry stream or flags");
    }

    match (msg, op) {
        (2, 1) => Ok(Event::Cut),
        (2, 2) => Ok(Event::Emit),
        (2, 3) => Ok(Event::EmitCut),
        (3, 0) => Ok(Event::Done),
        _ => Err("unsupported geometry message"),
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub(crate) enum Topology {
    Points,
    LineStrip,
    TriangleStrip,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub(crate) enum Primitive {
    Point(u32),
    Line([u32; 2]),
    Triangle([u32; 3]),
}

pub(crate) struct GeometryStream<T> {
    topology: Topology,
    limit: u32,
    vertices: Vec<T>,
    primitives: Vec<Primitive>,
    strip: Vec<u32>,
    done: bool,
}

impl<T> GeometryStream<T> {
    pub(crate) fn new(
        topology: Topology,
        limit: u32
    ) -> Self {
        Self {
            topology,
            limit,
            vertices: Vec::new(),
            primitives: Vec::new(),
            strip: Vec::new(),
            done: false,
        }
    }

    fn emit(&mut self, vertex: T)
        -> Result<(), &'static str>
    {
        if self.vertices.len() >= self.limit as usize {
            return Err("geometry vertex limit exceeded");
        }

        let id = self.vertices.len() as u32;

        self.vertices.push(vertex);
        self.strip.push(id);

        let n = self.strip.len();

        match self.topology {
            Topology::Points => {
                self.primitives.push(
                    Primitive::Point(id)
                );
            }

            Topology::LineStrip if n >= 2 => {
                self.primitives.push(
                    Primitive::Line([
                        self.strip[n - 2],
                        self.strip[n - 1],
                    ])
                );
            }

            Topology::TriangleStrip if n >= 3 => {
                let a = self.strip[n - 3];
                let b = self.strip[n - 2];
                let c = self.strip[n - 1];

                let indices = if n % 2 == 1 {
                    [a, b, c]
                } else {
                    [b, a, c]
                };

                self.primitives.push(
                    Primitive::Triangle(indices)
                );
            }

            _ => {}
        }

        Ok(())
    }

    pub(crate) fn apply(
        &mut self,
        event: Event,
        vertex: Option<T>
    ) -> Result<(), &'static str> {
        if self.done {
            return Err("geometry invocation already finished");
        }

        match (event, vertex) {
            (Event::Emit, Some(v)) => self.emit(v),

            (Event::EmitCut, Some(v)) => {
                self.emit(v)?;
                self.strip.clear();
                Ok(())
            }

            (Event::Cut, None) => {
                self.strip.clear();
                Ok(())
            }

            (Event::Done, None) => {
                self.strip.clear();
                self.done = true;
                Ok(())
            }

            _ => Err("invalid geometry event payload"),
        }
    }

    pub(crate) fn finish(
        self
    ) -> Result<(Vec<T>, Vec<Primitive>), &'static str> {
        if !self.done {
            return Err("missing geometry completion");
        }

        Ok((self.vertices, self.primitives))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn legacy_messages() {
        assert_eq!(decode_event(18), Ok(Event::Cut));
        assert_eq!(decode_event(34), Ok(Event::Emit));
        assert_eq!(decode_event(50), Ok(Event::EmitCut));
        assert_eq!(decode_event(3), Ok(Event::Done));

        assert!(decode_event(9).is_err());
        assert!(decode_event(0x122).is_err());
        assert!(decode_event(0x8022).is_err());
    }

    #[test]
    fn three_vertices_one_triangle() {
        let mut g = GeometryStream::new(
            Topology::TriangleStrip, 3
        );

        for v in [10, 20, 30] {
            g.apply(Event::Emit, Some(v)).unwrap();
        }

        g.apply(Event::Cut, None).unwrap();
        g.apply(Event::Done, None).unwrap();

        let (vertices, primitives) = g.finish().unwrap();

        assert_eq!(vertices, vec![10, 20, 30]);
        assert_eq!(
            primitives,
            vec![Primitive::Triangle([0, 1, 2])]
        );
    }

    #[test]
    fn strip_winding_and_cut() {
        let mut g = GeometryStream::new(
            Topology::TriangleStrip, 7
        );

        for v in 0..4 {
            g.apply(Event::Emit, Some(v)).unwrap();
        }

        g.apply(Event::Cut, None).unwrap();

        g.apply(Event::Emit, Some(4)).unwrap();
        g.apply(Event::Emit, Some(5)).unwrap();
        g.apply(Event::EmitCut, Some(6)).unwrap();
        g.apply(Event::Done, None).unwrap();

        let (_, primitives) = g.finish().unwrap();

        assert_eq!(
            primitives,
            vec![
                Primitive::Triangle([0, 1, 2]),
                Primitive::Triangle([2, 1, 3]),
                Primitive::Triangle([4, 5, 6]),
            ]
        );
    }

    #[test]
    fn points_and_lines() {
        let mut p = GeometryStream::new(
            Topology::Points, 1
        );

        p.apply(Event::Emit, Some(8)).unwrap();
        p.apply(Event::Done, None).unwrap();

        assert_eq!(
            p.finish().unwrap().1,
            vec![Primitive::Point(0)]
        );

        let mut l = GeometryStream::new(
            Topology::LineStrip, 3
        );

        for v in 0..3 {
            l.apply(Event::Emit, Some(v)).unwrap();
        }

        l.apply(Event::Done, None).unwrap();

        assert_eq!(
            l.finish().unwrap().1,
            vec![
                Primitive::Line([0, 1]),
                Primitive::Line([1, 2]),
            ]
        );
    }

    #[test]
    fn fail_closed() {
        let mut g = GeometryStream::new(
            Topology::TriangleStrip, 1
        );

        assert!(g.apply(Event::Emit, None).is_err());

        g.apply(Event::Emit, Some(1)).unwrap();

        assert!(g.apply(Event::Emit, Some(2)).is_err());

        g.apply(Event::Done, None).unwrap();

        assert!(g.apply(Event::Cut, None).is_err());
        assert_eq!(g.finish().unwrap().0, vec![1]);

        assert!(
            GeometryStream::<u32>::new(
                Topology::Points, 1
            ).finish().is_err()
        );
    }
}


/// Standard DXIL pipeline metadata.
/// Independent of the console's LDS layout.
#[derive(Debug, Clone, PartialEq, Eq)]
pub(crate) struct GeometryIo {
    pub input_primitive: u32,
    pub output_topology: u32,
    pub stream_mask: u32,
    pub has_position: bool,
    pub max_vertices: u16,
    pub input_elements: u8,
    pub output_elements: u8,
    pub input_vectors: u8,
    pub output_vectors: [u8; 4],
}

fn word(bytes: &[u8], at: usize) -> Option<u32> {
    Some(u32::from_le_bytes(
        bytes.get(at..at.checked_add(4)?)?
            .try_into().ok()?
    ))
}

impl GeometryIo {
    pub(crate) fn from_psv(
        bytes: &[u8]
    ) -> Option<Self> {

        let size = word(bytes, 0)? as usize;

        if size < 36 || size % 4 != 0 {
            return None;
        }

        let r = bytes.get(4..4usize.checked_add(size)?)?;

        // DXIL Geometry shader kind.
        if r[24] != 2 {
            return None;
        }

        let max_vertices =
            u16::from_le_bytes([r[26], r[27]]);

        let stream_mask = word(r, 8)?;

        if !(1..=1024).contains(&max_vertices)
            || stream_mask == 0
            || stream_mask & !15 != 0
            || r[12] > 1
        {
            return None;
        }

        Some(Self {
            input_primitive: word(r, 0)?,
            output_topology: word(r, 4)?,
            stream_mask,
            has_position: r[12] != 0,
            max_vertices,
            input_elements: r[28],
            output_elements: r[29],
            input_vectors: r[31],
            output_vectors: r[32..36].try_into().ok()?,
        })
    }

    pub(crate) fn from_container(
        bytes: &[u8]
    ) -> Option<Self> {

        if bytes.get(..4)? != b"DXBC" {
            return None;
        }

        let size = word(bytes, 24)? as usize;
        let bytes = bytes.get(..size)?;
        let count = word(bytes, 28)? as usize;

        let end = 32usize.checked_add(
            count.checked_mul(4)?
        )?;

        if end > bytes.len() {
            return None;
        }

        let mut result = None;

        for i in 0..count {
            let at = word(bytes, 32 + i * 4)? as usize;

            if at < end {
                return None;
            }

            let start = at.checked_add(8)?;
            let tag = bytes.get(at..at.checked_add(4)?)?;
            let len = word(bytes, at.checked_add(4)?)? as usize;

            let payload = bytes.get(
                start..start.checked_add(len)?
            )?;

            if tag == b"PSV0" {
                if result.is_some() {
                    return None;
                }

                result = Some(Self::from_psv(payload)?);
            }
        }

        result
    }
}

#[cfg(test)]
mod metadata_tests {
    use super::*;

    fn fixture() -> Vec<u8> {
        let mut b = vec![0u8; 40];

        b[0..4].copy_from_slice(&36u32.to_le_bytes());
        b[4..8].copy_from_slice(&3u32.to_le_bytes());
        b[8..12].copy_from_slice(&5u32.to_le_bytes());
        b[12..16].copy_from_slice(&1u32.to_le_bytes());

        b[16] = 1;
        b[28] = 2;
        b[30..32].copy_from_slice(&3u16.to_le_bytes());

        b[32] = 2;
        b[33] = 5;
        b[35] = 2;
        b[36] = 5;

        b
    }

    #[test]
    fn reads_geometry_metadata() {
        let g = GeometryIo::from_psv(&fixture()).unwrap();

        assert_eq!(g.input_primitive, 3);
        assert_eq!(g.output_topology, 5);
        assert_eq!(g.stream_mask, 1);
        assert_eq!(g.max_vertices, 3);
        assert_eq!(g.input_elements, 2);
        assert_eq!(g.output_elements, 5);
        assert!(g.has_position);
    }

    #[test]
    fn rejects_invalid_metadata() {
        let mut b = fixture();

        assert!(GeometryIo::from_psv(&b[..39]).is_none());

        b[28] = 0;
        assert!(GeometryIo::from_psv(&b).is_none());

        b[28] = 2;
        b[30] = 0;
        assert!(GeometryIo::from_psv(&b).is_none());
    }

    #[test]
    fn reads_psv_from_container() {
        let psv = fixture();
        let size = 44 + psv.len();

        let mut b = vec![0u8; size];

        b[..4].copy_from_slice(b"DXBC");
        b[24..28].copy_from_slice(&(size as u32).to_le_bytes());
        b[28..32].copy_from_slice(&1u32.to_le_bytes());
        b[32..36].copy_from_slice(&36u32.to_le_bytes());
        b[36..40].copy_from_slice(b"PSV0");
        b[40..44].copy_from_slice(&(psv.len() as u32).to_le_bytes());
        b[44..].copy_from_slice(&psv);

        assert_eq!(
            GeometryIo::from_container(&b),
            GeometryIo::from_psv(&psv)
        );

        b[40..44].copy_from_slice(&u32::MAX.to_le_bytes());

        assert!(GeometryIo::from_container(&b).is_none());
    }
}


use crate::ir::{Program, Reg, Value};
use super::{Fields, Operand};

/// Preserves the original SSA outputs and execution mask.
/// Physical LDS slots are not yet Metal semantics.
#[derive(Debug)]
pub(crate) struct GeometryOutputPlan {
    pub base: Value,
    pub exec: [Value; 2],
    pub stride_bytes: usize,
    pub vertices: Vec<Vec<(usize, Value)>>,
    pub primitives: Vec<Primitive>,
}

pub(crate) fn collect_outputs(
    p: &Program,
    io: &GeometryIo,
) -> Result<GeometryOutputPlan, &'static str> {

    if !p.wave64
        || p.blocks.len() != 1
        || io.input_primitive != 3
        || io.output_topology != 5
        || io.stream_mask != 1
        || io.max_vertices != 3
        || !io.has_position
    {
        return Err("unsupported legacy geometry configuration");
    }

    let words = usize::from(io.output_vectors[0]) * 4;

    let expected: Vec<usize> = match words {
        20 => vec![
            0,1,2,3,4,8,9,10,11,12,13,16,17,18
        ],
        16 => vec![
            0,1,2,3,4,8,9,10,11,12,13,14
        ],
        _ => return Err("unsupported geometry record width"),
    };

    let block = &p.blocks[0];

    if !block.phis.is_empty()
        || block.insts.last().map(|i| i.name())
            != Some("s_endpgm")
    {
        return Err("unsupported geometry control flow");
    }

    let mut stream = GeometryStream::new(
        Topology::TriangleStrip,
        3
    );

    let mut record =
        std::collections::BTreeMap::<usize, Value>::new();

    let mut base: Option<Value> = None;
    let mut mask: Option<[Value; 2]> = None;
    let mut emitted = 0usize;
    let mut cut = false;
    let mut done = false;

    for inst in &block.insts {

        let name = inst.name();

        let read = |reg: Reg| {
            inst.reads.iter()
                .find(|r| r.0 == reg)
                .map(|r| r.1)
        };

        if base.is_some() && inst.writes.iter().any(
            |w| matches!(w.0, Reg::S(126) | Reg::S(127))
        ) {
            return Err("geometry output mask changed");
        }

        match &inst.fields {

            Fields::Ds {
                addr: Some(Operand::Vector {
                    reg: address, dwords: 1
                }),
                data,
                offset0,
                offset1,
                gds: false,
                ..
            } if name == "ds_write2_b32" => {

                if emitted >= 3 || cut || done || data.len() != 2 {
                    return Err("invalid geometry write phase");
                }

                let b = read(Reg::V(*address))
                    .ok_or("missing geometry LDS base")?;

                let m = [
                    read(Reg::S(126)).ok_or("missing EXEC low")?,
                    read(Reg::S(127)).ok_or("missing EXEC high")?,
                ];

                if base.is_some_and(|v| v != b)
                    || mask.is_some_and(|v| v != m)
                {
                    return Err("inconsistent geometry output base");
                }

                base = Some(b);
                mask = Some(m);

                for (operand, offset) in data.iter().zip([
                    *offset0 as usize,
                    *offset1 as usize,
                ]) {

                    let Operand::Vector {
                        reg, dwords: 1
                    } = operand else {
                        return Err("unsupported geometry store operand");
                    };

                    let slot = offset.checked_sub(emitted * words)
                        .ok_or("geometry store before record")?;

                    if slot >= words {
                        return Err("geometry store beyond record");
                    }

                    let v = read(Reg::V(*reg))
                        .ok_or("missing geometry output value")?;

                    if record.insert(slot, v).is_some() {
                        return Err("duplicate geometry output slot");
                    }
                }
            }

            Fields::Ds { .. } => {
                if base.is_some()
                    || !matches!(name, "ds_read_b32" | "ds_read2_b32")
                {
                    return Err("unsupported geometry LDS operation");
                }
            }

            Fields::Sopp { imm }
                if matches!(name, "s_sendmsg" | "s_sendmsghalt") =>
            {
                match decode_event(*imm)? {

                    Event::Emit => {

                        if emitted >= 3 || cut || done {
                            return Err("unexpected geometry emit");
                        }

                        if record.keys().copied()
                            .collect::<Vec<_>>() != expected
                        {
                            return Err("incomplete geometry record");
                        }

                        let vertex = std::mem::take(&mut record)
                            .into_iter().collect::<Vec<_>>();

                        stream.apply(Event::Emit, Some(vertex))?;

                        emitted += 1;
                    }

                    Event::Cut if emitted == 3 && !cut && !done => {
                        stream.apply(Event::Cut, None)?;
                        cut = true;
                    }

                    Event::Done if cut && !done => {
                        stream.apply(Event::Done, None)?;
                        done = true;
                    }

                    _ => return Err("unsupported geometry event order"),
                }
            }

            _ => {}
        }
    }

    if emitted != 3 || !cut || !done || !record.is_empty() {
        return Err("unfinished geometry output");
    }

    let base = base.ok_or("missing geometry output base")?;
    let exec = mask.ok_or("missing geometry execution mask")?;

    // Check that the actual SSA address definition has
    // the expected per-invocation record stride.
    let stride_bytes = words * 4 * 3;

    let def = block.insts.iter()
        .find(|i| i.writes.iter().any(|w| w.1 == base))
        .ok_or("missing geometry address definition")?;

    let Fields::Valu(v) = &def.fields else {
        return Err("unsupported geometry address definition");
    };

    if def.name() != "v_mad_u32_u24"
        || !matches!(
            v.src.first(),
            Some(Operand::Literal(n))
                if *n as usize == stride_bytes
        )
    {
        return Err("geometry address stride mismatch");
    }

    let (vertices, primitives) = stream.finish()?;

    Ok(GeometryOutputPlan {
        base,
        exec,
        stride_bytes,
        vertices,
        primitives,
    })
}


/// Physical input record with original SSA address
/// and byte-offset-to-value mapping.
#[derive(Debug)]
pub(crate) struct GeometryInputRecord {
    pub address: Value,
    pub words: Vec<(usize, Value)>,
}

pub(crate) fn collect_inputs(
    p: &Program,
    io: &GeometryIo,
    output: &GeometryOutputPlan,
) -> Result<Vec<GeometryInputRecord>, &'static str> {

    if !p.wave64 || p.blocks.len() != 1 {
        return Err("unsupported geometry input control flow");
    }

    let expected: &[usize] = match io.input_vectors {
        1 => &[0, 4, 8],
        2 => &[0, 4, 8, 16, 20],
        _ => return Err("unsupported geometry input width"),
    };

    let mut records: Vec<GeometryInputRecord> = Vec::new();
    let mut writing = false;

    for inst in &p.blocks[0].insts {

        let Fields::Ds {
            dst,
            addr,
            offset0,
            offset1,
            gds,
            ..
        } = &inst.fields else {
            continue;
        };

        if *gds {
            return Err("geometry GDS not supported");
        }

        let name = inst.name();

        if name == "ds_write2_b32" {
            writing = true;
            continue;
        }

        if writing {
            return Err("geometry read after output write");
        }

        let offsets = match name {
            "ds_read_b32" => {
                vec![
                    usize::from(*offset0)
                    + 256 * usize::from(*offset1)
                ]
            }
            "ds_read2_b32" => {
                vec![
                    usize::from(*offset0) * 4,
                    usize::from(*offset1) * 4,
                ]
            }
            _ => return Err("unsupported geometry input load"),
        };

        let Some(Operand::Vector {
            reg: ar, dwords: 1
        }) = addr else {
            return Err("unsupported geometry input address");
        };

        let Some(Operand::Vector {
            reg: dr, dwords
        }) = dst else {
            return Err("unsupported geometry input destination");
        };

        if usize::from(*dwords) != offsets.len() {
            return Err("geometry load width mismatch");
        }

        let read = |reg: Reg| {
            inst.reads.iter()
                .find(|r| r.0 == reg)
                .map(|r| r.1)
        };

        let address = read(Reg::V(*ar))
            .ok_or("missing geometry input address")?;

        let exec = [
            read(Reg::S(126)).ok_or("missing input EXEC low")?,
            read(Reg::S(127)).ok_or("missing input EXEC high")?,
        ];

        if exec != output.exec {
            return Err("geometry input/output mask mismatch");
        }

        let index = match records.iter().position(
            |r| r.address == address
        ) {
            Some(i) => i,
            None => {
                records.push(GeometryInputRecord {
                    address,
                    words: Vec::new(),
                });
                records.len() - 1
            }
        };

        for (i, offset) in offsets.into_iter().enumerate() {

            let reg = dr.checked_add(i as u8)
                .ok_or("geometry register overflow")?;

            let value = inst.writes.iter()
                .find(|w| w.0 == Reg::V(reg))
                .map(|w| w.1)
                .ok_or("missing geometry input SSA value")?;

            if records[index].words.iter().any(
                |w| w.0 == offset
            ) {
                return Err("duplicate geometry input slot");
            }

            records[index].words.push((offset, value));
        }
    }

    if records.len() != 3 {
        return Err("geometry input primitive width mismatch");
    }

    for record in &mut records {

        record.words.sort_by_key(|w| w.0);

        let slots: Vec<usize> =
            record.words.iter().map(|w| w.0).collect();

        if slots.as_slice() != expected {
            return Err("incomplete geometry input record");
        }
    }

    Ok(records)
}


#[derive(Debug, Clone, PartialEq, Eq)]
pub(crate) struct GeometrySignatureElement {
    pub semantic: String,
    pub index: u32,
    pub system_value: u32,
    pub component_type: u32,
    pub register: u32,
    pub mask: u8,
    pub usage_mask: u8,
    pub min_precision: u32,
}

fn signature_part<'a>(
    bytes: &'a [u8],
    wanted: &[u8; 4],
) -> Option<&'a [u8]> {

    if bytes.get(..4)? != b"DXBC" {
        return None;
    }

    let bytes = bytes.get(..word(bytes, 24)? as usize)?;
    let count = word(bytes, 28)? as usize;

    let end = 32usize.checked_add(
        count.checked_mul(4)?
    )?;

    if end > bytes.len() {
        return None;
    }

    let mut result = None;

    for i in 0..count {

        let at = word(bytes, 32 + i * 4)? as usize;

        if at < end {
            return None;
        }

        let tag = bytes.get(at..at.checked_add(4)?)?;
        let size = word(bytes, at.checked_add(4)?)? as usize;

        let start = at.checked_add(8)?;

        let part = bytes.get(
            start..start.checked_add(size)?
        )?;

        if tag == wanted {
            if result.is_some() {
                return None;
            }

            result = Some(part);
        }
    }

    result
}

fn read_geometry_signature(
    bytes: &[u8],
) -> Option<Vec<GeometrySignatureElement>> {

    let count = word(bytes, 0)? as usize;
    let start = word(bytes, 4)? as usize;

    let end = start.checked_add(count.checked_mul(32)?)?;

    if count > 128 || start < 8 || end > bytes.len() {
        return None;
    }

    let mut result = Vec::new();

    for i in 0..count {

        let p = start + i * 32;

        let stream = word(bytes, p)?;
        let name = word(bytes, p + 4)? as usize;
        let register = word(bytes, p + 20)?;
        let mask = bytes[p + 24];
        let usage = bytes[p + 25];

        if stream != 0
            || name < end
            || register >= 32
            || mask == 0
            || mask & !15 != 0
        {
            return None;
        }

        let tail = bytes.get(name..)?;
        let n = tail.iter().position(|b| *b == 0)?;
        let semantic = std::str::from_utf8(
            &tail[..n]
        ).ok()?.to_owned();

        if semantic.is_empty() {
            return None;
        }

        result.push(GeometrySignatureElement {
            semantic,
            index: word(bytes, p + 8)?,
            system_value: word(bytes, p + 12)?,
            component_type: word(bytes, p + 16)?,
            register,
            mask,
            usage_mask: usage,
            min_precision: word(bytes, p + 28)?,
        });
    }

    Some(result)
}

#[derive(Debug)]
pub(crate) struct GeometrySignatureLink {
    pub inputs: Vec<GeometrySignatureElement>,
    pub outputs: Vec<GeometrySignatureElement>,
    pub input_layout_matches: bool,
    pub output_layout_matches: bool,
}

fn signature_slots(
    elements: &[GeometrySignatureElement],
    input: bool,
    used_only: bool,
) -> Vec<usize> {

    let mut result = Vec::new();

    for e in elements {

        let mask = if !used_only {
            e.mask
        } else if input {
            e.mask & e.usage_mask
        } else {
            e.mask & !e.usage_mask
        };

        for component in 0..4usize {

            if mask & (1u8 << component) != 0 {
                result.push(
                    e.register as usize * 4 + component
                );
            }
        }
    }

    result.sort_unstable();
    result.dedup();
    result
}

pub(crate) fn link_geometry_signatures(
    container: &[u8],
    io: &GeometryIo,
    input: &[GeometryInputRecord],
    output: &GeometryOutputPlan,
) -> Result<GeometrySignatureLink, &'static str> {

    let inputs = read_geometry_signature(
        signature_part(container, b"ISG1")
            .ok_or("missing geometry input signature")?
    ).ok_or("invalid geometry input signature")?;

    let outputs = read_geometry_signature(
        signature_part(container, b"OSG1")
            .ok_or("missing geometry output signature")?
    ).ok_or("invalid geometry output signature")?;

    if inputs.len() != usize::from(io.input_elements)
        || outputs.len() != usize::from(io.output_elements)
    {
        return Err("geometry signature count mismatch");
    }

    let input_slots: Vec<usize> = input.first()
        .ok_or("missing physical geometry inputs")?
        .words.iter().map(|w| w.0 / 4).collect();

    let output_slots: Vec<usize> = output.vertices.first()
        .ok_or("missing physical geometry outputs")?
        .iter().map(|w| w.0).collect();

    let input_layout_matches =
        input_slots == signature_slots(&inputs, true, false)
        || input_slots == signature_slots(&inputs, true, true);

    let output_layout_matches =
        output_slots == signature_slots(&outputs, false, false)
        || output_slots == signature_slots(&outputs, false, true);

    Ok(GeometrySignatureLink {
        inputs,
        outputs,
        input_layout_matches,
        output_layout_matches,
    })
}


/// Recover the logical input vertex from packed ES-GS offsets.
/// Reject address forms outside the recognized RDNA2 layout.
pub(crate) fn geometry_vertex_index(
    p: &Program,
    address: Value,
) -> Result<u32, &'static str> {

    if !p.wave64 || p.blocks.len() != 1 {
        return Err("unsupported geometry input control flow");
    }

    let def = |v: Value| {
        p.blocks[0].insts.iter().find(
            |i| i.writes.iter().any(|&(_, w)| w == v)
        )
    };

    let entry = |r: Reg, v: Value| {
        p.inputs.iter().any(|&(reg, val)| reg == r && val == v)
    };

    let inst = def(address)
        .ok_or("geometry input address has no definition")?;

    let Fields::Valu(v) = &inst.fields else {
        return Err("unsupported geometry input address");
    };

    if v.neg != 0 || v.abs != 0
        || v.clamp || v.omod != 0
        || v.dpp.is_some()
    {
        return Err("modified geometry input address");
    }

    if inst.name() == "v_and_b32" && v.sdwa.is_none() {

        let [
            Operand::Literal(mask),
            Operand::Vector { reg, dwords: 1 }
        ] = v.src.as_slice()
        else {
            return Err("unsupported geometry address mask");
        };

        if *mask != 0x3fffc {
            return Err("unexpected geometry address mask");
        }

        let shifted = inst.reads.iter()
            .find(|&&(r, _)| r == Reg::V(*reg))
            .map(|&(_, value)| value)
            .ok_or("missing geometry shifted address")?;

        let shift = def(shifted)
            .ok_or("missing geometry shift definition")?;

        let Fields::Valu(s) = &shift.fields else {
            return Err("invalid geometry address shift");
        };

        if shift.name() != "v_lshlrev_b32"
            || s.sdwa.is_some()
            || s.dpp.is_some()
            || s.neg != 0
            || s.abs != 0
            || s.clamp
            || s.omod != 0
        {
            return Err("unsupported geometry address shift");
        }

        let [
            Operand::Const(130),
            Operand::Vector { reg: source, dwords: 1 }
        ] = s.src.as_slice()
        else {
            return Err("unsupported geometry offset source");
        };

        let value = shift.reads.iter()
            .find(|&&(r, _)| r == Reg::V(*source))
            .map(|&(_, value)| value)
            .ok_or("missing packed geometry offset")?;

        if !entry(Reg::V(*source), value) {
            return Err("geometry offset is not an entry register");
        }

        return match *source {
            0 => Ok(0),
            1 => Ok(2),
            _ => Err("unexpected packed geometry offset register"),
        };
    }

    if inst.name() == "v_lshlrev_b32" {

        let sw = v.sdwa.as_ref()
            .ok_or("missing geometry high-half selection")?;

        if sw.dst_sel != 6
            || sw.dst_unused != 0
            || sw.src_sel != [6, 5]
            || sw.sext != 0
        {
            return Err("unsupported geometry SDWA selection");
        }

        let [
            Operand::Scalar { code, dwords: 1 },
            Operand::Vector { reg: 0, dwords: 1 }
        ] = v.src.as_slice()
        else {
            return Err("unsupported geometry high-half operands");
        };

        let amount = inst.reads.iter()
            .find(|&&(r, _)| r == Reg::S(*code))
            .map(|&(_, value)| value)
            .ok_or("missing geometry shift amount")?;

        let amount_def = def(amount)
            .ok_or("missing geometry shift constant")?;

        if amount_def.name() != "s_mov_b32" {
            return Err("dynamic geometry shift");
        }

        let Fields::Sop { src, .. } = &amount_def.fields else {
            return Err("invalid geometry shift constant");
        };

        if !matches!(src.as_slice(), [Operand::Const(130)]) {
            return Err("unexpected geometry shift constant");
        }

        let packed = inst.reads.iter()
            .find(|&&(r, _)| r == Reg::V(0))
            .map(|&(_, value)| value)
            .ok_or("missing geometry vertex one")?;

        if entry(Reg::V(0), packed) {
            return Ok(1);
        }
    }

    Err("unproven geometry vertex index")
}


/// Convert the complete primitive record size to DWORDs per vertex.
pub(crate) fn geometry_vertex_stride(
    bytes: usize,
    vertices: usize,
) -> Result<usize, &'static str> {

    if vertices != 3 || bytes % 12 != 0 {
        return Err("invalid geometry primitive stride");
    }

    let words = bytes / 12;

    if !matches!(words, 16 | 20) {
        return Err("unsupported geometry vertex stride");
    }

    Ok(words)
}

#[cfg(test)]
mod v45_geometry_stride_tests {
    use super::*;

    #[test]
    fn primitive_stride_is_not_vertex_stride() {
        assert_eq!(geometry_vertex_stride(240, 3), Ok(20));
        assert_eq!(geometry_vertex_stride(192, 3), Ok(16));
        assert!(geometry_vertex_stride(240, 1).is_err());
        assert!(geometry_vertex_stride(241, 3).is_err());
        assert!(geometry_vertex_stride(80, 3).is_err());
    }
}

/// Recover output SSA words for the selected geometry emit.
pub(crate) fn geometry_output_at(
    p: &Program,
    site: usize,
    stride: usize,
) -> Result<Vec<(usize, Value)>, &'static str> {

    if !p.wave64 || p.blocks.len() != 1
        || !matches!(stride, 16 | 20)
    {
        return Err("unsupported geometry output layout");
    }

    let insts = &p.blocks[0].insts;

    let target = insts.get(site)
        .ok_or("missing geometry emit site")?;

    if target.name() != "s_sendmsg"
        || !matches!(target.fields, Fields::Sopp { imm: 34 })
    {
        return Err("not a geometry emit site");
    }

    let mut vertex = 0usize;
    let mut words = Vec::new();
    let mut base = None;
    let mut exec = None;

    for inst in &insts[..site] {

        if inst.name() == "s_sendmsg" {

            if !matches!(
                inst.fields,
                Fields::Sopp { imm: 34 }
            ) {
                return Err("unexpected geometry message");
            }

            vertex += 1;
            words.clear();
            continue;
        }

        if inst.name() != "ds_write2_b32" {
            continue;
        }

        let Fields::Ds {
            addr: Some(Operand::Vector { reg, dwords: 1 }),
            data,
            offset0,
            offset1,
            gds: false,
            ..
        } = &inst.fields else {
            return Err("unsupported geometry output store");
        };

        if data.len() != 2 || vertex >= 3 {
            return Err("invalid geometry output store");
        }

        let read = |reg: Reg| {
            inst.reads.iter()
                .find(|&&(r, _)| r == reg)
                .map(|&(_, v)| v)
        };

        let address = read(Reg::V(*reg))
            .ok_or("missing geometry output address")?;

        let mask = [
            read(Reg::S(126))
                .ok_or("missing geometry EXEC low")?,
            read(Reg::S(127))
                .ok_or("missing geometry EXEC high")?,
        ];

        if base.is_some_and(|v| v != address)
            || exec.is_some_and(|v| v != mask)
        {
            return Err("inconsistent geometry output ring");
        }

        base = Some(address);
        exec = Some(mask);

        for (operand, offset) in data.iter().zip([
            usize::from(*offset0),
            usize::from(*offset1),
        ]) {

            let Operand::Vector { reg, dwords: 1 } = operand
            else {
                return Err("unsupported geometry output operand");
            };

            let slot = offset.checked_sub(vertex * stride)
                .ok_or("geometry output before vertex base")?;

            if slot >= stride
                || words.iter().any(|&(s, _)| s == slot)
            {
                return Err("invalid geometry output slot");
            }

            let value = read(Reg::V(*reg))
                .ok_or("missing geometry output SSA value")?;

            words.push((slot, value));
        }
    }

    if vertex >= 3 {
        return Err("too many geometry vertices");
    }

    let expected: &[usize] = match stride {
        20 => &[0,1,2,3,4,8,9,10,11,12,13,16,17,18],
        16 => &[0,1,2,3,4,8,9,10,11,12,13,14],
        _ => return Err("invalid geometry vertex stride"),
    };

    words.sort_unstable_by_key(|&(slot, _)| slot);

    if words.iter().map(|&(s, _)| s)
        .collect::<Vec<_>>().as_slice() != expected
    {
        return Err("incomplete geometry output vertex");
    }

    Ok(words)
}
