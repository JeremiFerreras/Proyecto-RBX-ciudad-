//! Joins the binary map with what is in src/ and writes a binary .rbxl.
//!
//!   rbxl-build <map.rbxl> <src.rbxlx> <output.rbxl>
//!
//! <src.rbxlx> is src/ packed by `tools/place.py build`. Rules:
//! - An instance of src that the map does not have (same parent, name and class) is added.
//! - A script that both have takes its properties from src.
//! - Anything else that both have, services included, stays as it is in the map.

use rbx_dom_weak::{types::Ref, WeakDom};
use std::{collections::HashSet, env, error::Error, fs::File, io::BufReader, io::BufWriter};

fn is_script(class: &str) -> bool {
    matches!(class, "Script" | "LocalScript" | "ModuleScript")
}

fn merge(
    map: &mut WeakDom,
    src: &mut WeakDom,
    map_parent: Ref,
    src_parent: Ref,
    used: &mut HashSet<Ref>,
) {
    for child in src.get_by_ref(src_parent).unwrap().children().to_vec() {
        let (name, class) = {
            let instance = src.get_by_ref(child).unwrap();
            (instance.name.clone(), instance.class)
        };
        // Siblings that share name and class are paired in order.
        let found = map
            .get_by_ref(map_parent)
            .unwrap()
            .children()
            .iter()
            .copied()
            .find(|r| {
                let other = map.get_by_ref(*r).unwrap();
                !used.contains(r) && other.class == class && other.name == name
            });
        match found {
            Some(target) => {
                used.insert(target);
                if is_script(class.as_str()) {
                    let properties = src.get_by_ref(child).unwrap().properties.clone();
                    let instance = map.get_by_ref_mut(target).unwrap();
                    for (key, value) in properties {
                        // The map keeps the identity of the instance.
                        if key.as_str() != "UniqueId" && key.as_str() != "HistoryId" {
                            instance.properties.insert(key, value);
                        }
                    }
                }
                merge(map, src, target, child, used);
            }
            None => {
                src.transfer(child, map, map_parent);
                used.insert(child);
            }
        }
    }
}

/// Scripts of the map that src/ does not know about.
fn unknown_scripts(map: &WeakDom, used: &HashSet<Ref>) -> Vec<String> {
    let mut found = Vec::new();
    let mut pending: Vec<(Ref, String)> = map
        .root()
        .children()
        .iter()
        .map(|r| (*r, String::new()))
        .collect();
    while let Some((referent, parent)) = pending.pop() {
        let instance = map.get_by_ref(referent).unwrap();
        let path = format!("{parent}/{}", instance.name);
        if is_script(instance.class.as_str()) && !used.contains(&referent) {
            found.push(path.clone());
        }
        pending.extend(instance.children().iter().map(|r| (*r, path.clone())));
    }
    found
}

fn main() -> Result<(), Box<dyn Error>> {
    let args: Vec<String> = env::args().skip(1).collect();
    let [map_path, src_path, output] = args.as_slice() else {
        return Err("usage: rbxl-build <map.rbxl> <src.rbxlx> <output.rbxl>".into());
    };
    let mut map = rbx_binary::from_reader(BufReader::new(File::open(map_path)?))?;
    let options = rbx_xml::DecodeOptions::new()
        .property_behavior(rbx_xml::DecodePropertyBehavior::ReadUnknown);
    let mut src = rbx_xml::from_reader(BufReader::new(File::open(src_path)?), options)?;

    let (map_root, src_root) = (map.root_ref(), src.root_ref());
    let mut used = HashSet::new();
    merge(&mut map, &mut src, map_root, src_root, &mut used);
    for path in unknown_scripts(&map, &used) {
        println!("::warning::el mapa trae un script que no está en src/: {path}");
    }

    let roots = map.root().children().to_vec();
    rbx_binary::to_writer(BufWriter::new(File::create(output)?), &map, &roots)?;
    println!("Wrote {output}");
    Ok(())
}
