//
//  TextFieldDynamicWidth.swift
//  Embr
//
//  Created by Blaine Miller on 9/29/24.
//

import SwiftUI

struct TextFieldDynamicWidth: View {
    let title: String
    @Binding var value: Double
    
    @State private var textRect = CGRect()
    
    var body: some View {
        ZStack {
            Text(value == 0 ? title : String(value)).background(GlobalGeometryGetter(rect: $textRect)).layoutPriority(1).opacity(0)
            HStack {
                TextField(title, value: $value, format: .number)
                .frame(width: textRect.width)
            }
        }
    }
}


//
//  GlobalGeometryGetter
//
// source: https://stackoverflow.com/a/56729880/3902590
//

struct GlobalGeometryGetter: View {
    @Binding var rect: CGRect

    var body: some View {
        return GeometryReader { geometry in
            self.makeView(geometry: geometry)
        }
    }

    func makeView(geometry: GeometryProxy) -> some View {
        DispatchQueue.main.async {
            self.rect = geometry.frame(in: .global)
        }

        return Rectangle().fill(Color.clear)
    }
}
