#!/usr/bin/env swift
import AppKit
import Foundation

// Package the retained artwork with native APIs; no runtime dependency.
// Run from the project root: swift scripts/make-app-icons.swift
let root=URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
let master=root.appendingPathComponent("Design/AppIcon-master.png")
guard let image=NSImage(contentsOf:master) else { fatalError("Missing app icon master") }
let catalog=root.appendingPathComponent("Shared/Assets.xcassets")
let icons=catalog.appendingPathComponent("AppIcon.appiconset")
try FileManager.default.createDirectory(at:icons,withIntermediateDirectories:true)

func writeJSON(_ object: [String:Any], to url: URL) throws {
    try JSONSerialization.data(withJSONObject:object,options:[.prettyPrinted,.sortedKeys]).write(to:url,options:.atomic)
}
func render(size: Int, alpha: Bool, name: String) throws {
    guard let rgb=CGColorSpace(name:CGColorSpace.sRGB),
        let pixels=CGContext(data:nil,width:size,height:size,bitsPerComponent:8,bytesPerRow:0,
            space:rgb,bitmapInfo:alpha ? CGImageAlphaInfo.premultipliedLast.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue)
        else { fatalError("Cannot create icon bitmap") }
    let context=NSGraphicsContext(cgContext:pixels,flipped:false)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current=context
    context.imageInterpolation = .high
    let bounds=NSRect(x:0,y:0,width:size,height:size)
    if alpha { NSColor.clear.setFill(); bounds.fill(using:.copy) }
    else { NSColor(srgbRed:119.0/255,green:154.0/255,blue:200.0/255,alpha:1).setFill(); bounds.fill() }
    image.draw(in:bounds,from:.zero,operation:.sourceOver,fraction:1)
    NSGraphicsContext.restoreGraphicsState()
    guard let output=pixels.makeImage(),
        let data=NSBitmapImageRep(cgImage:output).representation(using:.png,properties:[:]) else { fatalError("Cannot encode PNG") }
    try data.write(to:icons.appendingPathComponent(name),options:.atomic)
}

var images: [[String:String]]=[]
for points in [16,32,128,256,512] {
    for scale in [1,2] {
        let name="mac-\(points)@\(scale)x.png"
        try render(size:points*scale,alpha:true,name:name)
        images.append(["filename":name,"idiom":"mac","size":"\(points)x\(points)","scale":"\(scale)x"])
    }
}
try render(size:1024,alpha:false,name:"ios-1024.png")
images.append(["filename":"ios-1024.png","idiom":"universal","platform":"ios","size":"1024x1024"])
let info: [String:Any] = ["author":"xcode","version":1]
try writeJSON(["info":info],to:catalog.appendingPathComponent("Contents.json"))
try writeJSON(["images":images,"info":info],to:icons.appendingPathComponent("Contents.json"))
print("Wrote 10 Mac icon renditions and one opaque 1024px iOS icon.")
