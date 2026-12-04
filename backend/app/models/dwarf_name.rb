# Generated display names for demo players. Visitors never type names, so there
# is no free text for anyone to abuse.
module DwarfName
  FIRST = %w[
    Brokk Durin Thrain Hilda Bruni Gerda Torvald Sigrun Orla Balin Dagny Fenna
    Grimm Helga Ingrid Korin Magni Nyra Oskar Runa Sten Thyra Ulfa Vigdis
  ].freeze
  EPITHET = %w[
    Ironbeard Stonefist Deepdelve Coalbrow Gemcutter Anvilhand Copperpick
    Granitejaw Lodefinder Flintheart Ashbraid Silvervein
  ].freeze

  def self.generate
    "#{FIRST.sample} #{EPITHET.sample}"
  end
end
