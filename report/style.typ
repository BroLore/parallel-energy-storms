#let Template(
  title: "Title",
  authors: "Authors",
  date: "Date",
  lang: "en",
  doc
) = {

  set page(
    paper: "a4",
    margin: (
      top: 2cm,
      left: 2cm,
      right: 2cm,
      bottom: 2.5cm,
    ),


    // Page number footer
    footer: context {
      set text(size: 9pt, fill: luma(120)) // Smaller, subtle grey text
      align(right)[
        // Use move to push it outside the standard margins
        #move(dx: 1cm, dy: 0.6cm)[
          #counter(page).display("1")
        ]
      ]
    }
  )
  
  set columns(gutter: 16pt)

  set text(
    font: "STIX Two Text",
    size: 10pt,
    lang: lang,
    hyphenate: auto,
    spacing: .22em // Distance between letters
  )

  set par(
    first-line-indent: 0pt,
    justify: true,
    linebreaks: "optimized",
    leading: 0.55em,
    spacing: 1em
  )

  // Bibliography:
  set bibliography(style: "ieee")

  // Headings:
  set heading(
    numbering: "1.1.1",
    hanging-indent: 2em
  )
  show heading.where(level: 1): set text(size: 14pt)
  show heading.where(level: 2): set text(size: 12pt)
  show heading.where(level: 3): set text(size: 10pt)

  show heading: set block(below: 1.2em)
  show heading: it => if it.numbering == none { it } else { block(counter(heading).display(it.numbering) + h(1.5em) + it.body) }

  show selector(<nonumber>): set heading(numbering: none)

  // Tables:
  show table: set par(justify: false)
  show table.cell.where(y: 0): strong
  set table(
    stroke: (x, y) => {
      (top: 0.7pt + black)
      (bottom: 0.7pt + black)
    },
    align: (x, y) => (
      if x > 0 { center }
      else { left }
    )
  )

  // Header and Document:
  text(size: 16pt, weight: "bold", title)
  v(0pt)
  linebreak()
  for (author) in (authors) {
    author.name + if author != authors.last() { ", " } else { "" }
  }
  linebreak()
  [ 
   #v(0.75cm)
  #doc
  ]
}

// for hilighting incomplete parts
#let deactivate-text(body) = text(gray)[#body]

// for hilighting stuff to do
#let todo(body) = text(red)[#body]