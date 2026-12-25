-- ============================================================================
-- UniKhoj Seed Script: 160 Real International Universities (10 per Country)
-- Fixed for UUID `id` column using deterministic md5(slug)::uuid
-- ============================================================================

BEGIN;

WITH countries(country_code, country_name) AS (
  VALUES
    ('US', 'USA'),
    ('GB', 'UK'),
    ('CA', 'Canada'),
    ('AU', 'Australia'),
    ('DE', 'Germany'),
    ('SG', 'Singapore'),
    ('IE', 'Ireland'),
    ('NZ', 'New Zealand'),
    ('NL', 'Netherlands'),
    ('FR', 'France'),
    ('JP', 'Japan'),
    ('KR', 'South Korea'),
    ('CN', 'China'),
    ('IT', 'Italy'),
    ('FI', 'Finland'),
    ('AE', 'UAE')
),
seed(slug, name, location, country_code, ranking, fee_min, fee_max, scholarship_info, courses, domain, is_featured) AS (
  VALUES
    -- USA (10)
    ('intl-us-mit', 'Massachusetts Institute of Technology', 'Cambridge, Massachusetts', 'US', '#1', 59750, 64310, 'Need-Based MIT Financial Aid (Up to 100%); Research Assistantships; Fulbright Foreign Student Program', ARRAY['Computer Science & AI', 'Electrical Engineering', 'Mechanical Engineering', 'Economics'], 'mit.edu', true),
    ('intl-us-harvard', 'Harvard University', 'Cambridge, Massachusetts', 'US', '#4', 56550, 61676, 'Harvard Need-Based Scholarship; Harvard Graduate Fellowships; Fulbright Grants', ARRAY['Computer Science', 'Economics', 'Data Science', 'Business Administration (MBA)'], 'harvard.edu', true),
    ('intl-us-stanford', 'Stanford University', 'Stanford, California', 'US', '#6', 61731, 65127, 'Knight-Hennessy Scholars; Stanford Need-Based Aid; Graduate Teaching Fellowships', ARRAY['Computer Science', 'AI & Robotics', 'Management Science', 'Bioengineering'], 'stanford.edu', false),
    ('intl-us-caltech', 'California Institute of Technology', 'Pasadena, California', 'US', '#10', 63255, 65898, 'Caltech Need-Based Financial Aid; SURF Research Fellowships; Merit Graduate Awards', ARRAY['Aerospace Engineering', 'Physics', 'Computer Science', 'Chemical Engineering'], 'caltech.edu', false),
    ('intl-us-uc-berkeley', 'University of California, Berkeley', 'Berkeley, California', 'US', '#12', 44008, 49500, 'Mastercard Foundation Scholars; Graduate Student Instructor Waivers; Berkeley Merit Fellowships', ARRAY['Electrical Engineering & CS', 'Data Science', 'Business (Haas)', 'Civil Engineering'], 'berkeley.edu', false),
    ('intl-us-uchicago', 'University of Chicago', 'Chicago, Illinois', 'US', '#21', 63801, 66939, 'UChicago Odyssey & Need-Based Aid; Booth Merit Scholarships; Dean’s International Grants', ARRAY['Economics', 'Data Science', 'Public Policy', 'MBA (Booth)'], 'uchicago.edu', false),
    ('intl-us-columbia', 'Columbia University', 'New York, New York', 'US', '#34', 65524, 68400, 'Columbia Global Fellows; Need-Based International Aid; SEAS Merit Fellowships', ARRAY['Computer Science', 'Financial Engineering', 'Journalism', 'Business Administration'], 'columbia.edu', false),
    ('intl-us-cornell', 'Cornell University', 'Ithaca, New York', 'US', '#16', 65204, 68380, 'Tata Scholarship (South Asia); Cornell Need-Based Aid; Cornell Graduate Fellowships', ARRAY['Computer Science', 'Hotel Administration', 'Architecture', 'Mechanical Engineering'], 'cornell.edu', false),
    ('intl-us-umich', 'University of Michigan', 'Ann Arbor, Michigan', 'US', '#44', 57273, 60946, 'Rackham International Fellowships; Ross Merit Awards; Global Wolverine Grants', ARRAY['Computer Science', 'Mechanical Engineering', 'Business (Ross)', 'Public Health'], 'umich.edu', false),
    ('intl-us-nyu', 'New York University', 'New York, New York', 'US', '#43', 58168, 62796, 'NYU International Need Aid; Tandon Merit Scholarships; Wagner Public Service Awards', ARRAY['Finance (Stern)', 'Computer Science (Tandon)', 'Data Science', 'Film & Media'], 'nyu.edu', false),

    -- UK (10)
    ('intl-gb-oxford', 'University of Oxford', 'Oxford, England', 'GB', '#3', 44000, 62000, 'Clarendon Fund (Full); Rhodes Scholarship; Chevening Scholarship', ARRAY['Computer Science', 'PPE (Politics, Philosophy & Economics)', 'Law', 'MBA (Saïd)'], 'ox.ac.uk', true),
    ('intl-gb-cambridge', 'University of Cambridge', 'Cambridge, England', 'GB', '#5', 43500, 59000, 'Gates Cambridge Scholarship; Cambridge Trust International; Commonwealth Scholarship', ARRAY['Computer Science', 'Engineering', 'Mathematics', 'Economics'], 'cam.ac.uk', true),
    ('intl-gb-imperial', 'Imperial College London', 'London, England', 'GB', '#2', 48000, 55000, 'President’s PhD & Master’s Awards; GREAT Scholarship; Imperial Business School Awards', ARRAY['Computing & AI', 'Mechanical Engineering', 'Bioengineering', 'MSc Finance'], 'imperial.ac.uk', false),
    ('intl-gb-ucl', 'University College London', 'London, England', 'GB', '#9', 39000, 52000, 'UCL Global Undergraduate Scholarship; UCL Global Masters Scholarship; Chevening', ARRAY['Architecture (Bartlett)', 'Computer Science', 'Economics', 'Public Health'], 'ucl.ac.uk', false),
    ('intl-gb-edinburgh', 'University of Edinburgh', 'Edinburgh, Scotland', 'GB', '#27', 34000, 47000, 'Edinburgh Global Research Awards; Scotland’s Saltire Scholarships; GREAT Awards', ARRAY['Artificial Intelligence', 'Informatics', 'Data Science', 'International Business'], 'ed.ac.uk', false),
    ('intl-gb-manchester', 'University of Manchester', 'Manchester, England', 'GB', '#34', 33000, 44000, 'Global Futures Scholarship; Equity & Merit Scholarships (South Asia); GREAT Awards', ARRAY['Computer Science', 'Civil Engineering', 'Finance & Accounting', 'Biotechnology'], 'manchester.ac.uk', false),
    ('intl-gb-kcl', 'King''s College London', 'London, England', 'GB', '#40', 35500, 49000, 'King’s International Scholarship; Desmond Tutu Scholarship; Chevening', ARRAY['International Management', 'Cyber Security', 'Nursing & Health', 'Law (LLB/LLM)'], 'kcl.ac.uk', false),
    ('intl-gb-lse', 'London School of Economics and Political Science', 'London, England', 'GB', '#50', 36000, 48000, 'LSE Undergraduate Support Scheme; Graduate Support Scheme; Commonwealth Awards', ARRAY['Economics', 'Finance', 'International Relations', 'Data Science'], 'lse.ac.uk', false),
    ('intl-gb-bristol', 'University of Bristol', 'Bristol, England', 'GB', '#54', 31500, 42000, 'Think Big Scholarship (Up to £26,000); Bristol International Merit; Chevening', ARRAY['Aerospace Engineering', 'Computer Science', 'Data Science', 'Business Analytics'], 'bristol.ac.uk', false),
    ('intl-gb-warwick', 'University of Warwick', 'Coventry, England', 'GB', '#69', 32000, 45000, 'Warwick Undergraduate Global Excellence; Chancellor’s International Award; WBS Scholarships', ARRAY['Business & Management (WBS)', 'Computer Science', 'Economics', 'Cyber Security'], 'warwick.ac.uk', false),

    -- Canada (10)
    ('intl-ca-toronto', 'University of Toronto', 'Toronto, Ontario', 'CA', '#25', 42000, 49500, 'Lester B. Pearson International Scholarship; U of T International Merit; Connaught Awards', ARRAY['Computer Science', 'Engineering Science', 'Rotman Commerce', 'Life Sciences'], 'utoronto.ca', true),
    ('intl-ca-mcgill', 'McGill University', 'Montreal, Quebec', 'CA', '#29', 31000, 44000, 'McCall MacBain Scholarships; McGill Major Entrance Award; Graduate Excellence Awards', ARRAY['Software Engineering', 'Computer Science', 'Desautels Management', 'Neuroscience'], 'mcgill.ca', true),
    ('intl-ca-ubc', 'University of British Columbia', 'Vancouver, British Columbia', 'CA', '#38', 35000, 45500, 'International Major Entrance Scholarship; Outstanding International Student Award; Four Year Fellowships', ARRAY['Computer Science', 'Sauder Business', 'Civil Engineering', 'Forestry & Sustainability'], 'ubc.ca', false),
    ('intl-ca-alberta', 'University of Alberta', 'Edmonton, Alberta', 'CA', '#96', 24500, 33000, 'International Entrance Leadership Award; President’s International Distinction; Graduate Tuition Awards', ARRAY['Computing Science (AI)', 'Petroleum Engineering', 'Business', 'Nursing'], 'ualberta.ca', false),
    ('intl-ca-waterloo', 'University of Waterloo', 'Waterloo, Ontario', 'CA', '#115', 38000, 52000, 'International Student Entrance Award; President’s Scholarship of Distinction; David Johnston Awards', ARRAY['Computer Science (Co-op)', 'Software Engineering', 'Mechatronics', 'Actuarial Science'], 'uwaterloo.ca', false),
    ('intl-ca-western', 'Western University', 'London, Ontario', 'CA', '#120', 30000, 40000, 'International President’s Entrance Award; Western Scholarship of Excellence; Graduate Funding', ARRAY['Ivey Business', 'Computer Science', 'Mechanical Engineering', 'Data Analytics'], 'uwo.ca', false),
    ('intl-ca-mcmaster', 'McMaster University', 'Hamilton, Ontario', 'CA', '#176', 32000, 43000, 'Woo Family International Award; McMaster Honour Awards; International Excellence Award', ARRAY['Health Sciences', 'Software Engineering', 'DeGroote Business', 'Biomedical Engineering'], 'mcmaster.ca', false),
    ('intl-ca-queens', 'Queen''s University', 'Kingston, Ontario', 'CA', '#193', 34000, 45000, 'Queen’s International Admission Scholarship; Principal’s Scholarship; Graduate Fellowships', ARRAY['Smith Commerce', 'Mining Engineering', 'Computing', 'Economics'], 'queensu.ca', false),
    ('intl-ca-calgary', 'University of Calgary', 'Calgary, Alberta', 'CA', '#198', 21500, 31000, 'International Entrance Scholarship; Eyes High Doctoral Awards; Alberta Graduate Excellence', ARRAY['Data Science & Analytics', 'Energy Engineering', 'Computer Science', 'Haskayne Business'], 'ucalgary.ca', false),
    ('intl-ca-sfu', 'Simon Fraser University', 'Burnaby, British Columbia', 'CA', '#319', 25500, 33500, 'Undergraduate Scholars Entrance Award; SFU Graduate Fellowships; International Merit Grants', ARRAY['Computing Science', 'Beedie Business', 'Mechatronic Systems', 'Interactive Arts'], 'sfu.ca', false),

    -- Australia (10)
    ('intl-au-melbourne', 'University of Melbourne', 'Melbourne, Victoria', 'AU', '#13', 31000, 39000, 'Melbourne International Undergraduate Award; Melbourne Research Scholarship; Australia Awards', ARRAY['Information Technology', 'Master of Management', 'Data Science', 'Biomedicine'], 'unimelb.edu.au', true),
    ('intl-au-sydney', 'University of Sydney', 'Sydney, New South Wales', 'AU', '#18', 32500, 41000, 'Vice-Chancellor’s International Scholarship; Sydney International Student Award (20%); RTP Stipend', ARRAY['Computer Science', 'Master of Commerce', 'Nursing', 'Civil Engineering'], 'sydney.edu.au', true),
    ('intl-au-unsw', 'UNSW Sydney', 'Sydney, New South Wales', 'AU', '#19', 31500, 39500, 'International Scientia Coursework Award; Australia’s Global University Award; Future of Change Award', ARRAY['Software Engineering', 'Artificial Intelligence', 'Finance (AGSM)', 'Renewable Energy'], 'unsw.edu.au', false),
    ('intl-au-anu', 'Australian National University', 'Canberra, ACT', 'AU', '#30', 30000, 37500, 'ANU Chancellor’s International Scholarship (25%-50%); HDR Merit Scholarship; Australia Awards', ARRAY['Computing & Cybernetics', 'International Relations', 'Economics', 'Actuarial Studies'], 'anu.edu.au', false),
    ('intl-au-monash', 'Monash University', 'Melbourne, Victoria', 'AU', '#37', 29500, 36500, 'Monash International Leadership Award; Monash International Merit ($10k/yr); Research Grants', ARRAY['Pharmacy & Pharmacology', 'Data Science', 'Business Analytics', 'Nursing'], 'monash.edu', false),
    ('intl-au-uq', 'University of Queensland', 'Brisbane, Queensland', 'AU', '#40', 29000, 36000, 'UQ International Excellence Award (25%); Destination Australia; Graduate School Scholarships', ARRAY['Biotechnology', 'Computer Science', 'Mining & Civil Engineering', 'MBA'], 'uq.edu.au', false),
    ('intl-au-uwa', 'University of Western Australia', 'Perth, Western Australia', 'AU', '#77', 27000, 34000, 'Global Excellence Scholarship (Up to AUD $48,000); Regional Study Post-Study Benefits', ARRAY['Data Science', 'Civil & Mining Engineering', 'Marine Science', 'Commerce'], 'uwa.edu.au', false),
    ('intl-au-adelaide', 'University of Adelaide', 'Adelaide, South Australia', 'AU', '#82', 26500, 33500, 'Global Citizens Scholarship (15%-30%); Global Academic Excellence (50%)', ARRAY['Cyber Security', 'Machine Learning', 'Wine & Agriculture', 'Health Sciences'], 'adelaide.edu.au', false),
    ('intl-au-uts', 'University of Technology Sydney', 'Sydney, New South Wales', 'AU', '#88', 26000, 32500, 'UTS South Asia Postgraduate Award (25%); Vice-Chancellor’s International Scholarship', ARRAY['Artificial Intelligence', 'Cyber Security', 'Nursing', 'Interaction Design'], 'uts.edu.au', false),
    ('intl-au-rmit', 'RMIT University', 'Melbourne, Victoria', 'AU', '#123', 23500, 29500, 'RMIT South Asia Merit Award (20%); Future Leaders Scholarship', ARRAY['Design & Architecture', 'Information Technology', 'Supply Chain & Logistics', 'Engineering'], 'rmit.edu.au', false),

    -- Germany (10)
    ('intl-de-tum', 'Technical University of Munich', 'Munich, Bavaria', 'DE', '#28', 4400, 6600, 'Deutschlandstipendium; DAAD Scholarships; TUM Tuition Waiver for Merit', ARRAY['Informatics & AI', 'Mechanical Engineering', 'Data Engineering', 'Management & Technology'], 'tum.de', true),
    ('intl-de-lmu', 'LMU Munich', 'Munich, Bavaria', 'DE', '#59', 350, 900, 'DAAD Graduate Grants; Deutschlandstipendium; LMU Study Grant', ARRAY['Physics', 'Data Science', 'Economics', 'Neurosciences'], 'lmu.de', true),
    ('intl-de-heidelberg', 'Heidelberg University', 'Heidelberg, Baden-Württemberg', 'DE', '#84', 3300, 3800, 'DAAD EPOS Scholarships; Deutschlandstipendium; Baden-Württemberg Stipendium', ARRAY['Molecular Biotechnology', 'Scientific Computing', 'Economics', 'Medicine'], 'uni-heidelberg.de', false),
    ('intl-de-fu-berlin', 'Freie Universität Berlin', 'Berlin, Berlin', 'DE', '#97', 700, 1100, 'DAAD Scholarships; Einstein Fellowship; Deutschlandstipendium', ARRAY['Data Science', 'Biochemistry', 'Public Economics', 'Computational Sciences'], 'fu-berlin.de', false),
    ('intl-de-rwth-aachen', 'RWTH Aachen University', 'Aachen, North Rhine-Westphalia', 'DE', '#99', 700, 1200, 'RWTH Education Fund; DAAD Grants; STIBET International Support', ARRAY['Automotive Engineering', 'Robotic Systems', 'Electrical Engineering', 'Computer Science'], 'rwth-aachen.de', false),
    ('intl-de-kit', 'Karlsruhe Institute of Technology', 'Karlsruhe, Baden-Württemberg', 'DE', '#102', 3300, 3800, 'DAAD Research Grants; HECTOR School Fellowships; Deutschlandstipendium', ARRAY['Mechatronics & IT', 'Mechanical Engineering', 'Optics & Photonics', 'Energy Engineering'], 'kit.edu', false),
    ('intl-de-hu-berlin', 'Humboldt-Universität zu Berlin', 'Berlin, Berlin', 'DE', '#126', 700, 1100, 'DAAD Study Scholarships; Deutschlandstipendium; Heinrich Böll Foundation', ARRAY['Economics & Management', 'Computer Science', 'Statistics', 'Agricultural Sciences'], 'hu-berlin.de', false),
    ('intl-de-tu-berlin', 'Technische Universität Berlin', 'Berlin, Berlin', 'DE', '#147', 700, 1200, 'DAAD Scholarships; STIBET Graduation Grants; Deutschlandstipendium', ARRAY['Computer Science', 'Industrial Engineering', 'Urban Design', 'Innovation Management'], 'tu.berlin', false),
    ('intl-de-freiburg', 'University of Freiburg', 'Freiburg, Baden-Württemberg', 'DE', '#212', 3300, 3700, 'DAAD EPOS; Freiburg International Student Grant; Deutschlandstipendium', ARRAY['Embedded Systems', 'Renewable Energy', 'Computer Science', 'Environmental Governance'], 'uni-freiburg.de', false),
    ('intl-de-gottingen', 'University of Göttingen', 'Göttingen, Lower Saxony', 'DE', '#252', 800, 1200, 'DAAD Grants; Lower Saxony Scholarships; Deutschlandstipendium', ARRAY['Applied Data Science', 'Forest Sciences', 'Development Economics', 'Physics'], 'uni-goettingen.de', false),

    -- Singapore (10)
    ('intl-sg-nus', 'National University of Singapore', 'Singapore, Singapore', 'SG', '#8', 23500, 36000, 'ASEAN & Science/Tech Undergraduate Award; NUS Graduate Research Scholarship; MOE Tuition Grant', ARRAY['Computer Science', 'Business Analytics', 'Quantitative Finance', 'Engineering'], 'nus.edu.sg', true),
    ('intl-sg-ntu', 'Nanyang Technological University', 'Singapore, Singapore', 'SG', '#15', 22000, 34000, 'Nanyang Global Scholarship; NTU Research Scholarship; MOE Tuition Grant', ARRAY['AI & Data Science', 'Electrical Engineering', 'Nanyang MBA', 'Materials Science'], 'ntu.edu.sg', true),
    ('intl-sg-smu', 'Singapore Management University', 'Singapore, Singapore', 'SG', '#585', 34000, 40000, 'Lee Kong Chian Scholars; SMU Global Impact Scholarship; Merit Tuition Grants', ARRAY['Applied Finance', 'Information Systems', 'Business Management', 'Data Science & Analytics'], 'smu.edu.sg', false),
    ('intl-sg-sutd', 'Singapore University of Technology and Design', 'Singapore, Singapore', 'SG', '#440', 22500, 30000, 'SUTD Global Merit Scholarship; President’s Graduate Fellowship; MOE Tuition Grant', ARRAY['Computer Science & Design', 'Architecture & Sustainable Design', 'Engineering Product Dev', 'Cybersecurity'], 'sutd.edu.sg', false),
    ('intl-sg-sit', 'Singapore Institute of Technology', 'Singapore, Singapore', 'SG', '#700', 17500, 24500, 'SIT Bond-Free Scholarships; Industry-Sponsored Tuition Grants', ARRAY['Information Security', 'Robotics Systems', 'Hospitality Business', 'Pharmaceutical Engineering'], 'singaporetech.edu.sg', false),
    ('intl-sg-suss', 'Singapore University of Social Sciences', 'Singapore, Singapore', 'SG', '#750', 14500, 21000, 'SUSS Global Excellence Award; Financial Assistance Bursaries', ARRAY['Digital Media', 'Business Analytics', 'FinTech', 'Early Childhood Education'], 'suss.edu.sg', false),
    ('intl-sg-insead', 'INSEAD Asia Campus Singapore', 'Singapore, Singapore', 'SG', '#120', 52000, 98000, 'INSEAD Diversity Scholarship; Merit-Based Asia Grants', ARRAY['Master in Management', 'Global MBA', 'Executive Finance'], 'insead.edu', false),
    ('intl-sg-essec', 'ESSEC Business School Asia-Pacific', 'Singapore, Singapore', 'SG', '#240', 28000, 44000, 'ESSEC Academic Excellence Award; Regional Diversity Scholarship', ARRAY['Global BBA', 'MSc Finance', 'MSc Data Sciences & Business Analytics'], 'essec.edu', false),
    ('intl-sg-jcu', 'James Cook University Singapore', 'Singapore, Singapore', 'SG', '#445', 19500, 27000, 'JCU Singapore Merit Scholarship (Up to 100%); International Grant', ARRAY['Information Technology', 'MBA', 'Hospitality & Tourism', 'Psychology'], 'jcu.edu.sg', false),
    ('intl-sg-curtin', 'Curtin Singapore', 'Singapore, Singapore', 'SG', '#174', 18500, 25500, 'Curtin Singapore Merit Scholarship (25%); Academic Achievement Grant', ARRAY['Commerce & Finance', 'Logistics & Supply Chain', 'Cyber Security', 'Data Science'], 'curtin.edu.sg', false),

    -- Ireland (10)
    ('intl-ie-tcd', 'Trinity College Dublin', 'Dublin, Leinster', 'IE', '#87', 23500, 32000, 'Global Excellence Postgraduate Scholarship; Government of Ireland International Award', ARRAY['Computer Science', 'Data Science', 'Business Analytics', 'International Management'], 'tcd.ie', true),
    ('intl-ie-ucd', 'University College Dublin', 'Dublin, Leinster', 'IE', '#126', 22500, 31000, 'UCD Global Excellence Scholarship (50%-100%); GOI-IES Scholarship', ARRAY['Computer Science', 'Smurfit Business Analytics', 'Bioengineering', 'Finance'], 'ucd.ie', true),
    ('intl-ie-galway', 'University of Galway', 'Galway, Connacht', 'IE', '#273', 18500, 26500, 'Hardiman PhD & Postgraduate Merit Awards; South Asia Merit Scholarship', ARRAY['AI & Machine Learning', 'Biomedical Science', 'Cloud Computing', 'International Accounting'], 'universityofgalway.ie', false),
    ('intl-ie-ucc', 'University College Cork', 'Cork, Munster', 'IE', '#273', 19000, 26000, 'UCC SEFS International Scholarship (25%); Quercus Talented Students', ARRAY['Data Science & Analytics', 'Information Systems', 'Food Science', 'Pharmaceuticals'], 'ucc.ie', false),
    ('intl-ie-dcu', 'Dublin City University', 'Dublin, Leinster', 'IE', '#421', 17000, 23000, 'DCU International Merit Scholarship; Government of Ireland Award', ARRAY['Computing & AI', 'Digital Marketing', 'Finance', 'Electronic Systems'], 'dcu.ie', false),
    ('intl-ie-ul', 'University of Limerick', 'Limerick, Munster', 'IE', '#421', 16500, 22500, 'Jim Kemmy India & South Asia Scholarship; UL Merit Awards', ARRAY['Software Engineering', 'AI & Machine Learning', 'Supply Chain', 'Mechatronics'], 'ul.ie', false),
    ('intl-ie-maynooth', 'Maynooth University', 'Maynooth, Kildare', 'IE', '#801', 16000, 20500, 'Maynooth International Taught Master’s Award; John & Pat Hume Fellowship', ARRAY['Computer Science', 'Data Science', 'Business Management', 'Robotics'], 'maynoothuniversity.ie', false),
    ('intl-ie-tud', 'Technological University Dublin', 'Dublin, Leinster', 'IE', '#851', 14500, 19000, 'TU Dublin Centenary Scholarship; International Student Grant', ARRAY['Cybersecurity', 'Software Development', 'Hospitality Management', 'Civil Engineering'], 'tudublin.ie', false),
    ('intl-ie-rcsi', 'RCSI University of Medicine and Health Sciences', 'Dublin, Leinster', 'IE', '#220', 28000, 59000, 'RCSI International Merit Grant; Postgraduate Research Stipends', ARRAY['Medicine (MB BCh)', 'Pharmacy', 'Physiotherapy', 'Healthcare Management'], 'rcsi.com', false),
    ('intl-ie-griffith', 'Griffith College Dublin', 'Dublin, Leinster', 'IE', '#1201', 13500, 17500, 'Academic Merit Scholarship; South Asia Bursary', ARRAY['Computing Science', 'International Business', 'Pharmaceutical Business', 'Digital Media'], 'griffith.ie', false),

    -- New Zealand (10)
    ('intl-nz-auckland', 'University of Auckland', 'Auckland, Auckland', 'NZ', '#65', 24500, 33000, 'University of Auckland International Student Excellence Award; Manaaki NZ Scholarship', ARRAY['Computer Science', 'Civil Engineering', 'Data Science', 'Management'], 'auckland.ac.nz', true),
    ('intl-nz-otago', 'University of Otago', 'Dunedin, Otago', 'NZ', '#214', 22500, 29500, 'Otago Global Scholarships; Vice-Chancellor’s International Award', ARRAY['Health Sciences', 'Business Administration', 'Computer Science', 'Environmental Science'], 'otago.ac.nz', true),
    ('intl-nz-massey', 'Massey University', 'Palmerston North, Manawatu', 'NZ', '#239', 20500, 26500, 'Massey International Student Excellence Award; Manaaki NZ Scholarship', ARRAY['Aviation', 'Food Technology', 'Agriculture', 'Information Sciences'], 'massey.ac.nz', false),
    ('intl-nz-vuw', 'Victoria University of Wellington', 'Wellington, Wellington', 'NZ', '#244', 21500, 28000, 'Tongarewa Scholarship; Manaaki NZ Government Award', ARRAY['Software Engineering', 'Public Policy', 'Data Science', 'Architecture'], 'wgtn.ac.nz', false),
    ('intl-nz-waikato', 'University of Waikato', 'Hamilton, Waikato', 'NZ', '#235', 19500, 25500, 'University of Waikato International Excellence (Up to NZD $15,000)', ARRAY['Cyber Security', 'Computer Science', 'Management', 'Environmental Planning'], 'waikato.ac.nz', false),
    ('intl-nz-canterbury', 'University of Canterbury', 'Christchurch, Canterbury', 'NZ', '#261', 21000, 27500, 'UC International First Year Scholarship; Doctoral Scholarships', ARRAY['Civil Engineering', 'Computer Science', 'Forestry', 'Business Analytics'], 'canterbury.ac.nz', false),
    ('intl-nz-lincoln', 'Lincoln University', 'Lincoln, Canterbury', 'NZ', '#371', 19000, 24000, 'Lincoln International Pathway Merit Scholarship; Manaaki NZ', ARRAY['Agricultural Science', 'Landscape Architecture', 'Agribusiness', 'Tourism'], 'lincoln.ac.nz', false),
    ('intl-nz-aut', 'Auckland University of Technology', 'Auckland, Auckland', 'NZ', '#412', 21000, 27000, 'AUT International Scholarship (South Asia); Vice-Chancellor’s Award', ARRAY['Hospitality & Tourism', 'Software Development', 'Health Sciences', 'Marketing'], 'aut.ac.nz', false),
    ('intl-nz-ara', 'Ara Institute of Canterbury', 'Christchurch, Canterbury', 'NZ', '#1201', 14500, 18500, 'Ara International Merit Award; Regional Bursaries', ARRAY['Applied Management', 'Information Technology', 'Nursing', 'Culinary & Hospitality'], 'ara.ac.nz', false),
    ('intl-nz-otago-poly', 'Otago Polytechnic', 'Dunedin, Otago', 'NZ', '#1250', 14000, 18000, 'OP International Excellence Grant; Auckland Campus Merit Award', ARRAY['Applied Management', 'Information Technology', 'Design', 'Construction Management'], 'op.ac.nz', false),

    -- Netherlands (10)
    ('intl-nl-delft', 'Delft University of Technology', 'Delft, South Holland', 'NL', '#49', 18500, 23500, 'Justus & Louise van Effen Excellence Scholarship; NL Scholarship', ARRAY['Aerospace Engineering', 'Computer Science', 'Architecture', 'Civil Engineering'], 'tudelft.nl', true),
    ('intl-nl-amsterdam', 'University of Amsterdam', 'Amsterdam, North Holland', 'NL', '#55', 14500, 22000, 'Amsterdam Merit Scholarship; Amsterdam Excellence Scholarship', ARRAY['Data Science & AI', 'Economics', 'Communication Science', 'Psychology'], 'uva.nl', true),
    ('intl-nl-utrecht', 'Utrecht University', 'Utrecht, Utrecht', 'NL', '#105', 14000, 21500, 'Utrecht Excellence Scholarships; NL Scholarship', ARRAY['Artificial Intelligence', 'Life Sciences', 'Sustainable Development', 'Economics'], 'uu.nl', false),
    ('intl-nl-eindhoven', 'Eindhoven University of Technology', 'Eindhoven, North Brabant', 'NL', '#136', 16500, 22000, 'ALSP Talent Scholarship; NL Scholarship', ARRAY['Embedded Systems', 'Data Science & AI', 'Mechanical Engineering', 'Industrial Design'], 'tue.nl', false),
    ('intl-nl-leiden', 'Leiden University', 'Leiden, South Holland', 'NL', '#141', 15500, 22000, 'Leiden University Excellence Scholarship (LExS); NL Scholarship', ARRAY['International Law', 'Computer Science', 'Biomedical Sciences', 'Astronomy'], 'universiteitleiden.nl', false),
    ('intl-nl-wageningen', 'Wageningen University & Research', 'Wageningen, Gelderland', 'NL', '#155', 17500, 22500, 'Africa & Asia Fellowship Programme; Anne van den Ban Fund', ARRAY['Food Technology', 'Environmental Sciences', 'Plant Sciences', 'Biotechnology'], 'wur.nl', false),
    ('intl-nl-groningen', 'University of Groningen', 'Groningen, Groningen', 'NL', '#159', 14500, 21500, 'Eric Bleumink Fund; NL Scholarship', ARRAY['Artificial Intelligence', 'International Business', 'Industrial Engineering', 'Energy'], 'rug.nl', false),
    ('intl-nl-erasmus', 'Erasmus University Rotterdam', 'Rotterdam, South Holland', 'NL', '#158', 15000, 24000, 'Erasmus Trustfonds; NL Scholarship; ISS Scholarship', ARRAY['Economics & Business (RSM)', 'Finance & Investments', 'Supply Chain', 'Health Economics'], 'eur.nl', false),
    ('intl-nl-vu-amsterdam', 'Vrije Universiteit Amsterdam', 'Amsterdam, North Holland', 'NL', '#221', 14000, 21000, 'VU Fellowship Programme (VUFP); NL Scholarship', ARRAY['Computer Science', 'Business Analytics', 'Econometrics', 'Neuroscience'], 'vu.nl', false),
    ('intl-nl-maastricht', 'Maastricht University', 'Maastricht, Limburg', 'NL', '#230', 13500, 20500, 'UM High Potential Scholarship; NL-High Potential Award', ARRAY['International Business', 'Data Science & AI', 'European Law', 'Public Health'], 'maastrichtuniversity.nl', false),

    -- France (10)
    ('intl-fr-psl', 'Université PSL', 'Paris, Île-de-France', 'FR', '#24', 4200, 18500, 'Eiffel Excellence Scholarship; PSL Excellence Grants; Charpak Scholarship', ARRAY['Applied Mathematics', 'Quantitative Economics', 'Artificial Intelligence', 'Physics'], 'psl.eu', true),
    ('intl-fr-ip-paris', 'Institut Polytechnique de Paris', 'Palaiseau, Île-de-France', 'FR', '#46', 15000, 20000, 'Eiffel Excellence Scholarship; IP Paris Merit Fellowship', ARRAY['Data & AI', 'Cybersecurity', 'Mechanical Engineering', 'Quantitative Finance'], 'ip-paris.fr', true),
    ('intl-fr-sorbonne', 'Sorbonne University', 'Paris, Île-de-France', 'FR', '#63', 3200, 4800, 'Charpak Master’s Scholarship; Eiffel Scholarship; Sorbonne Merit Awards', ARRAY['Computer Science', 'Physics', 'Applied Mathematics', 'Biotechnology'], 'sorbonne-universite.fr', false),
    ('intl-fr-paris-saclay', 'Université Paris-Saclay', 'Gif-sur-Yvette, Île-de-France', 'FR', '#73', 3200, 5200, 'IDEX International Master’s Scholarship; Eiffel Excellence Award', ARRAY['Mathematics', 'AI & Data Science', 'Nuclear Energy', 'Life Sciences'], 'universite-paris-saclay.fr', false),
    ('intl-fr-ens-lyon', 'École Normale Supérieure de Lyon', 'Lyon, Auvergne-Rhône-Alpes', 'FR', '#187', 3100, 4500, 'Ampère Excellence Scholarship; Eiffel Grants', ARRAY['Computer Science', 'Biosciences', 'Physics & Chemistry', 'Economics'], 'ens-lyon.fr', false),
    ('intl-fr-sciences-po', 'Sciences Po', 'Paris, Île-de-France', 'FR', '#242', 16000, 22500, 'Émile Boutmy Scholarship; Eiffel Excellence Scholarship', ARRAY['International Affairs', 'Public Policy', 'International Development', 'Economics'], 'sciencespo.fr', false),
    ('intl-fr-ponts', 'École des Ponts ParisTech', 'Marne-la-Vallée, Île-de-France', 'FR', '#205', 6500, 18500, 'Eiffel Scholarship; Charpak Program; Ponts Foundation Aid', ARRAY['Civil & Structural Engineering', 'Transport & Logistics', 'Finance', 'Energy'], 'ecoledesponts.fr', false),
    ('intl-fr-grenoble', 'Université Grenoble Alpes', 'Grenoble, Auvergne-Rhône-Alpes', 'FR', '#334', 3000, 4400, 'IDEX Graduate School Scholarship; Eiffel Grants', ARRAY['Microelectronics', 'Computer Science', 'Physics', 'Earth Sciences'], 'univ-grenoble-alpes.fr', false),
    ('intl-fr-hec', 'HEC Paris', 'Jouy-en-Josas, Île-de-France', 'FR', '#150', 28000, 60000, 'HEC Foundation Excellence Award; Eiffel Scholarship', ARRAY['Master in Management', 'MSc International Finance', 'MBA', 'Data Science for Business'], 'hec.edu', false),
    ('intl-fr-edhec', 'EDHEC Business School', 'Lille, Hauts-de-France', 'FR', '#290', 22000, 36000, 'EDHEC Excellence Scholarship (Up to 50%); Eiffel Scholarship', ARRAY['MSc Finance', 'Data Analytics & AI', 'Global Business', 'MBA'], 'edhec.edu', false),

    -- Japan (10)
    ('intl-jp-utokyo', 'The University of Tokyo', 'Tokyo, Tokyo', 'JP', '#32', 3800, 4900, 'MEXT Government Scholarship (Full); UTokyo Fellowship; JASSO Honors Grant', ARRAY['Computer Science', 'Mechanical Engineering', 'Public Policy (GraSPP)', 'Data Science'], 'u-tokyo.ac.jp', true),
    ('intl-jp-kyoto', 'Kyoto University', 'Kyoto, Kyoto', 'JP', '#50', 3800, 4900, 'MEXT Scholarship; Kyoto University Amgen Scholars; Tuition Exemption', ARRAY['Civil Engineering', 'Informatics', 'Energy Science', 'Agriculture'], 'kyoto-u.ac.jp', true),
    ('intl-jp-osaka', 'Osaka University', 'Suita, Osaka', 'JP', '#86', 3700, 4600, 'MEXT Scholarship; Osaka University Special Tuition Waiver; JASSO', ARRAY['Robotics & AI', 'Biotechnology', 'Chemistry', 'Applied Physics'], 'osaka-u.ac.jp', false),
    ('intl-jp-titech', 'Institute of Science Tokyo (Tokyo Tech)', 'Tokyo, Tokyo', 'JP', '#84', 4400, 5200, 'MEXT University Recommendation; Tsubame Scholarship; Full Tuition Waiver', ARRAY['Electrical Engineering', 'Artificial Intelligence', 'Materials Science', 'Architecture'], 'isct.ac.jp', false),
    ('intl-jp-tohoku', 'Tohoku University', 'Sendai, Miyagi', 'JP', '#107', 3700, 4500, 'MEXT Scholarship; Tohoku University President Fellowship', ARRAY['Future Global Leadership (FGL)', 'Materials Science', 'Aerospace', 'Chemistry'], 'tohoku.ac.jp', false),
    ('intl-jp-nagoya', 'Nagoya University', 'Nagoya, Aichi', 'JP', '#152', 3700, 4500, 'MEXT G30 Scholarship; Nagoya University Global 30 Tuition Waiver', ARRAY['Automotive Engineering', 'G30 English Programs', 'Physics', 'Biological Sciences'], 'en.nagoya-u.ac.jp', false),
    ('intl-jp-kyushu', 'Kyushu University', 'Fukuoka, Fukuoka', 'JP', '#167', 3700, 4500, 'MEXT Scholarship; Kyushu U Friendship Grant', ARRAY['Hydrogen Energy', 'Civil Engineering', 'Applied Chemistry', 'Architecture'], 'kyushu-u.ac.jp', false),
    ('intl-jp-hokkaido', 'Hokkaido University', 'Sapporo, Hokkaido', 'JP', '#173', 3700, 4500, 'MEXT Scholarship; Hokkaido University Special Grant', ARRAY['Modern Japanese Studies', 'Environmental Science', 'Agriculture', 'Engineering'], 'global.hokudai.ac.jp', false),
    ('intl-jp-waseda', 'Waseda University', 'Tokyo, Tokyo', 'JP', '#181', 8500, 12500, 'Waseda Partial Tuition Reduction (30%-50%); MEXT; Monbukagakusho', ARRAY['Political Science & Economics', 'Computer Science', 'International Liberal Studies', 'MBA'], 'waseda.jp', false),
    ('intl-jp-keio', 'Keio University', 'Tokyo, Tokyo', 'JP', '#188', 9000, 13500, 'Keio International Merit Award; JASSO Honors; MEXT', ARRAY['PEARL Economics', 'Science & Technology', 'Media Design', 'Business (KBS)'], 'keio.ac.jp', false),

    -- South Korea (10)
    ('intl-kr-snu', 'Seoul National University', 'Seoul, Seoul', 'KR', '#31', 4500, 7200, 'Global Korea Scholarship (GKS); SNU Global Scholarship (Full Tuition + Living)', ARRAY['Computer Science & Engineering', 'Global MBA', 'Biotechnology', 'Data Science'], 'en.snu.ac.kr', true),
    ('intl-kr-kaist', 'KAIST (Korea Advanced Institute of Science & Technology)', 'Daejeon, Daejeon', 'KR', '#53', 5500, 7500, 'KAIST International Student Scholarship (100% Tuition + Stipend); GKS', ARRAY['AI & Robotics', 'Computer Science', 'Aerospace Engineering', 'Bio & Brain Engineering'], 'kaist.ac.kr', true),
    ('intl-kr-yonsei', 'Yonsei University', 'Seoul, Seoul', 'KR', '#56', 6800, 9800, 'Global Korea Scholarship (GKS); Yonsei Global Leader Fellowship', ARRAY['Underwood International College', 'Business', 'Artificial Intelligence', 'Biomedical Engineering'], 'yonsei.ac.kr', false),
    ('intl-kr-korea-u', 'Korea University', 'Seoul, Seoul', 'KR', '#67', 6500, 9500, 'Global KU Scholarship (50%-100%); GKS Government Grant', ARRAY['International Studies', 'Business Administration', 'Cyber Defense', 'AI Engineering'], 'korea.edu', false),
    ('intl-kr-postech', 'POSTECH (Pohang University of Science & Technology)', 'Pohang, Gyeongsangbuk-do', 'KR', '#98', 5200, 6800, 'POSTECH Fellowship (Full Tuition + Stipend); GKS', ARRAY['Computer Science', 'Materials Science', 'Chemical Engineering', 'Physics'], 'postech.ac.kr', false),
    ('intl-kr-skku', 'Sungkyunkwan University', 'Seoul, Seoul', 'KR', '#123', 6200, 8800, 'Samsung Global Scholarship; SKKU International Merit (Up to 100%); GKS', ARRAY['Global Economics', 'Semiconductor Engineering', 'Software', 'SKK GSB MBA'], 'skku.edu', false),
    ('intl-kr-hanyang', 'Hanyang University', 'Seoul, Seoul', 'KR', '#162', 6000, 8400, 'Hanyang International Excellence (50%-100%); GKS', ARRAY['Data Science', 'Automotive Engineering', 'Architecture', 'Information Systems'], 'hanyang.ac.kr', false),
    ('intl-kr-kyunghee', 'Kyung Hee University', 'Seoul, Seoul', 'KR', '#328', 5800, 7800, 'KHU International Freshman Award; GKS', ARRAY['Hospitality Management', 'International Studies', 'Computer Engineering', 'Media'], 'khu.ac.kr', false),
    ('intl-kr-sogang', 'Sogang University', 'Seoul, Seoul', 'KR', '#575', 6000, 8200, 'Sogang Global Scholarship; TOPIK Merit Waiver; GKS', ARRAY['Business & Finance', 'Media & Entertainment', 'Computer Science', 'International Studies'], 'wwwe.sogang.ac.kr', false),
    ('intl-kr-ewha', 'Ewha Womans University', 'Seoul, Seoul', 'KR', '#511', 5900, 8000, 'EGPP (Full Tuition + Dorm + Stipend); ISS Merit Award; GKS', ARRAY['International Studies', 'Cyber Security', 'Global Business', 'Pharmacy'], 'ewha.ac.kr', false),

    -- China (10)
    ('intl-cn-pku', 'Peking University', 'Beijing, Beijing', 'CN', '#14', 4200, 8500, 'Chinese Government Scholarship (CSC); Yenching Academy Fellowship; Beijing Gov Scholarship', ARRAY['Computer Science', 'Guanghua Management', 'Yenching China Studies', 'Clinical Medicine'], 'english.pku.edu.cn', true),
    ('intl-cn-tsinghua', 'Tsinghua University', 'Beijing, Beijing', 'CN', '#20', 4500, 9200, 'Schwarzman Scholars (Full); CSC Full Scholarship; Tsinghua Tuition Grant', ARRAY['Computer Science & AI', 'Schwarzman Scholars', 'Architecture', 'Civil Engineering'], 'tsinghua.edu.cn', true),
    ('intl-cn-fudan', 'Fudan University', 'Shanghai, Shanghai', 'CN', '#39', 4000, 7800, 'CSC Scholarship; Shanghai Government Scholarship; Fudan Merit Award', ARRAY['MBBS (Medicine)', 'Economics', 'Data Science', 'International Business'], 'fudan.edu.cn', false),
    ('intl-cn-sjtu', 'Shanghai Jiao Tong University', 'Shanghai, Shanghai', 'CN', '#45', 4200, 8200, 'CSC Full Scholarship; Shanghai Gov Class A; SJTU Fellowship', ARRAY['Mechanical Engineering', 'Computer Science', 'Antai MBA', 'Electrical Engineering'], 'en.sjtu.edu.cn', false),
    ('intl-cn-zju', 'Zhejiang University', 'Hangzhou, Zhejiang', 'CN', '#47', 4100, 6800, 'CSC Scholarship; Zhejiang Provincial Award; ZJU International Scholarship', ARRAY['MBBS (Medicine)', 'Computer Science', 'Civil Engineering', 'Global Commerce'], 'zju.edu.cn', false),
    ('intl-cn-ustc', 'University of Science and Technology of China', 'Hefei, Anhui', 'CN', '#133', 3600, 5200, 'USTC Fellowship (Full + Stipend); CAS-TWAS President’s Fellowship; CSC', ARRAY['Quantum Physics', 'Computer Science', 'Materials Science', 'Applied Math'], 'en.ustc.edu.cn', false),
    ('intl-cn-nju', 'Nanjing University', 'Nanjing, Jiangsu', 'CN', '#145', 3500, 5600, 'CSC Scholarship; Jiangsu Jasmine Scholarship; NJU Merit Waiver', ARRAY['Software Engineering', 'Environmental Science', 'Finance', 'Chinese Studies'], 'nju.edu.cn', false),
    ('intl-cn-whu', 'Wuhan University', 'Wuhan, Hubei', 'CN', '#194', 3400, 5800, 'CSC Full Scholarship; Hubei Provincial Award; WHU Merit Grant', ARRAY['MBBS (Medicine)', 'Remote Sensing & GIS', 'Software Engineering', 'Civil Engineering'], 'en.whu.edu.cn', false),
    ('intl-cn-tongji', 'Tongji University', 'Shanghai, Shanghai', 'CN', '#192', 3600, 6400, 'CSC Scholarship; Shanghai Government Scholarship', ARRAY['Architecture & Urban Planning', 'Civil Engineering', 'MBBS', 'Automotive Engineering'], 'en.tongji.edu.cn', false),
    ('intl-cn-hit', 'Harbin Institute of Technology', 'Harbin, Heilongjiang', 'CN', '#252', 3200, 4800, 'CSC Full Scholarship; HIT Outstanding International Student Award', ARRAY['Robotics & Automation', 'Aerospace Engineering', 'Computer Science', 'Civil Engineering'], 'en.hit.edu.cn', false),

    -- Italy (10)
    ('intl-it-polimi', 'Politecnico di Milano', 'Milan, Lombardy', 'IT', '#111', 4100, 4400, 'DSU Need-Based Scholarship (Full + Stipend); PoliMi Platinum/Gold Merit Award', ARRAY['Architecture', 'Industrial Design', 'Computer Science & Engineering', 'Mechanical Engineering'], 'polimi.it', true),
    ('intl-it-sapienza', 'Sapienza University of Rome', 'Rome, Lazio', 'IT', '#132', 1100, 3200, 'LazioDisco DSU Scholarship; Invest Your Talent in Italy', ARRAY['Artificial Intelligence', 'Data Science', 'Business Management', 'Architecture'], 'uniroma1.it', true),
    ('intl-it-bologna', 'University of Bologna', 'Bologna, Emilia-Romagna', 'IT', '#133', 2200, 3600, 'ER.GO Regional Scholarship (DSU); Unibo Action 1&2 Grants', ARRAY['Artificial Intelligence', 'Economics & Finance', 'Automation Engineering', 'Business Admin'], 'unibo.it', false),
    ('intl-it-padua', 'University of Padua', 'Padua, Veneto', 'IT', '#236', 2800, 3300, 'Padua International Excellence Scholarship; Veneto DSU Grant', ARRAY['Data Science', 'Computer Engineering', 'Psychological Science', 'Medicine & Surgery'], 'unipd.it', false),
    ('intl-it-polito', 'Politecnico di Torino', 'Turin, Piedmont', 'IT', '#241', 2800, 4100, 'EDISU Piemonte DSU Scholarship; TOPoliTO International Grant', ARRAY['Automotive Engineering', 'Computer Engineering', 'Architecture', 'Data Science'], 'polito.it', false),
    ('intl-it-unimi', 'University of Milan', 'Milan, Lombardy', 'IT', '#285', 2200, 3800, 'DSU Lombardia Scholarship; Excellence Scholarship (UniMi)', ARRAY['Computer Science', 'Data Science for Economics', 'Medicine (IMS)', 'Pharmaceutical Sciences'], 'unimi.it', false),
    ('intl-it-pisa', 'University of Pisa', 'Pisa, Tuscany', 'IT', '#382', 2400, 2900, 'DSU Toscana Scholarship; University of Pisa Merit Grants', ARRAY['Computer Science & Networking', 'Data Science', 'Aerospace', 'Economics'], 'unipi.it', false),
    ('intl-it-cafoscari', 'Ca'' Foscari University of Venice', 'Venice, Veneto', 'IT', '#428', 2300, 3100, 'Ca’ Foscari Honours Scholarship; Veneto DSU', ARRAY['Global Development', 'Economics & Finance', 'Computer Science', 'Digital Management'], 'unive.it', false),
    ('intl-it-florence', 'University of Florence', 'Florence, Tuscany', 'IT', '#375', 2300, 2900, 'DSU Toscana Regional Award; Invest Your Talent in Italy', ARRAY['Architecture', 'Fashion & Design', 'Economics & Development', 'Mechanical Engineering'], 'unifi.it', false),
    ('intl-it-bocconi', 'Bocconi University', 'Milan, Lombardy', 'IT', '#310', 16500, 19500, 'Bocconi Merit Award (100% Tuition); Bocconi Need-Based Award', ARRAY['Economics & Management', 'Finance', 'Data Science & Business Analytics', 'International Politics'], 'unibocconi.eu', false),

    -- Finland (10)
    ('intl-fi-helsinki', 'University of Helsinki', 'Helsinki, Uusimaa', 'FI', '#117', 14000, 19500, 'University of Helsinki Scholarship (50%-100% + Grant); Finland Scholarship', ARRAY['Computer Science', 'Data Science', 'Environmental Change', 'Economics'], 'helsinki.fi', true),
    ('intl-fi-aalto', 'Aalto University', 'Espoo, Uusimaa', 'FI', '#113', 13000, 18500, 'Aalto University Excellence Scholarship (50%-100%); Finland Scholarship', ARRAY['Machine Learning & AI', 'Industrial Design', 'Business Analytics', 'Computer Science'], 'aalto.fi', true),
    ('intl-fi-turku', 'University of Turku', 'Turku, Southwest Finland', 'FI', '#375', 11000, 14500, 'UTU Tuition Fee Waiver (50%-100%); Finland Scholarship', ARRAY['Information Security', 'Data Analytics', 'Drug Development', 'Global IT Management'], 'utu.fi', false),
    ('intl-fi-jyvaskyla', 'University of Jyväskylä', 'Jyväskylä, Central Finland', 'FI', '#475', 10500, 14000, 'JYU Scholarship (50%-100%); Finland Scholarship', ARRAY['Artificial Intelligence', 'Educational Sciences', 'Information Systems', 'Corporate Finance'], 'jyu.fi', false),
    ('intl-fi-tampere', 'Tampere University', 'Tampere, Pirkanmaa', 'FI', '#462', 11500, 14500, 'Tampere University Tuition Waiver (50%-100%); Early Bird Discount', ARRAY['Computing Sciences', 'Automation Engineering', 'Robotics', 'Sustainable Architecture'], 'tuni.fi', false),
    ('intl-fi-lut', 'LUT University', 'Lappeenranta, South Karelia', 'FI', '#336', 10500, 15000, 'LUT Merit Scholarship (50%-100%); Early Bird Tuition Grant', ARRAY['Software Engineering', 'Energy Systems', 'Business Analytics', 'Circular Economy'], 'lut.fi', false),
    ('intl-fi-oulu', 'University of Oulu', 'Oulu, North Ostrobothnia', 'FI', '#344', 11000, 14500, 'Oulu International Scholarship (50%-75%); Finland Scholarship', ARRAY['Wireless Communications (6G)', 'Computer Science', 'Biomedical Engineering', 'Business'], 'oulu.fi', false),
    ('intl-fi-uef', 'University of Eastern Finland', 'Kuopio, North Savo', 'FI', '#580', 9800, 13000, 'UEF Tuition Waiver (50%); Finland Scholarship', ARRAY['Photonics', 'Data Science', 'Public Health', 'Forestry'], 'uef.fi', false),
    ('intl-fi-abo', 'Åbo Akademi University', 'Turku, Southwest Finland', 'FI', '#631', 11000, 13500, 'ÅAU Tuition Fee Scholarship (50%-100%)', ARRAY['Information Technology', 'Chemical Engineering', 'Governance of Digitalization', 'Biomedical'], 'abo.fi', false),
    ('intl-fi-vaasa', 'University of Vaasa', 'Vaasa, Ostrobothnia', 'FI', '#901', 11000, 14500, 'Vaasa First-Year Excellence Waiver (50%); Merit Continuation Grant', ARRAY['Smart Energy', 'Finance', 'Strategic Business Development', 'Industrial Systems'], 'uwasa.fi', false),

    -- UAE (10)
    ('intl-ae-khalifa', 'Khalifa University', 'Abu Dhabi, Abu Dhabi', 'AE', '#202', 22000, 32000, 'Khalifa University Full Graduate Fellowship; Tier I/II Tuition Waivers (50%-100%)', ARRAY['Artificial Intelligence', 'Aerospace Engineering', 'Robotics', 'Petroleum Engineering'], 'ku.ac.ae', true),
    ('intl-ae-uaeu', 'United Arab Emirates University', 'Al Ain, Abu Dhabi', 'AE', '#261', 18500, 24000, 'UAEU Chancellor’s Fellowship (Full); International Undergraduate Merit (50%-100%)', ARRAY['Computer Engineering', 'Information Security', 'Business Administration', 'Civil Engineering'], 'uaeu.ac.ae', true),
    ('intl-ae-aus', 'American University of Sharjah', 'Sharjah, Sharjah', 'AE', '#332', 26500, 31000, 'AUS Chancellor’s Scholars Award (Up to 100%); Financial Grants (20%-50%)', ARRAY['Architecture', 'Computer Science', 'Finance', 'Electrical Engineering'], 'aus.edu', false),
    ('intl-ae-zayed', 'Zayed University', 'Dubai, Dubai', 'AE', '#691', 16500, 23000, 'Zayed University Merit Scholarship; Graduate Tuition Grants', ARRAY['Cyber Security', 'Business Transformation', 'Communication & Media', 'International Affairs'], 'zu.ac.ae', false),
    ('intl-ae-sharjah', 'University of Sharjah', 'Sharjah, Sharjah', 'AE', '#434', 14500, 22500, 'Academic Merit Scholarship (30%-50%); Graduate Assistantships', ARRAY['Computer Engineering', 'Medicine', 'Architecture', 'Business Administration'], 'sharjah.ac.ae', false),
    ('intl-ae-adu', 'Abu Dhabi University', 'Abu Dhabi, Abu Dhabi', 'AE', '#501', 13500, 19500, 'Chairman’s Scholarship (100%); Academic Merit Scholarship (20%-50%)', ARRAY['Cyber Security', 'Aviation', 'Business Administration (MBA)', 'Civil Engineering'], 'adu.ac.ae', false),
    ('intl-ae-hw-dubai', 'Heriot-Watt University Dubai', 'Dubai, Dubai', 'AE', '#256', 15500, 22500, 'Vice-Chancellor’s Merit Award (Up to 50%); Early Bird Grant', ARRAY['Data Science', 'Artificial Intelligence', 'Architectural Engineering', 'Finance'], 'hw.ac.uk', false),
    ('intl-ae-birm-dubai', 'University of Birmingham Dubai', 'Dubai, Dubai', 'AE', '#80', 26000, 34000, 'Academic Excellence Scholarship (Up to 40%); Chancellor’s Award', ARRAY['Computer Science & AI', 'Business Management', 'Mechanical Engineering', 'Data Science'], 'birmingham.ac.uk', false),
    ('intl-ae-cud', 'Canadian University Dubai', 'Dubai, Dubai', 'AE', '#523', 15500, 21500, 'Academic Excellence Scholarship (20%-50%); Transfer Pathway Grants', ARRAY['Cyber Security', 'Architecture', 'International Business', 'Digital Marketing'], 'cud.ac.ae', false),
    ('intl-ae-murdoch-dubai', 'Murdoch University Dubai', 'Dubai, Dubai', 'AE', '#436', 13500, 19500, 'Academic Merit Scholarship (Up to 40%); South Asia Bursary', ARRAY['Cyber Security & Forensics', 'Artificial Intelligence', 'Business Analytics', 'Media'], 'murdochuniversitydubai.com', false)
)
INSERT INTO public.universities (
  id, name, location, country, country_code, country_name,
  ranking, ranking_type, ranking_value, currency,
  yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee,
  scholarship_info, courses, highlights, logo_url, status, is_featured
)
SELECT
  md5(s.slug)::uuid,
  s.name,
  s.location,
  c.country_name,
  s.country_code,
  c.country_name,
  s.ranking,
  'QS',
  s.ranking,
  'USD',
  s.fee_min,
  s.fee_max,
  '$' || to_char(s.fee_min, 'FM999,999') || ' - $' || to_char(s.fee_max, 'FM999,999') || ' / yr',
  '$' || to_char(s.fee_min, 'FM999,999') || ' - $' || to_char(s.fee_max, 'FM999,999') || ' / yr',
  s.scholarship_info,
  to_jsonb(s.courses::TEXT[]),
  to_jsonb(ARRAY[
    'Globally Recognized QS World Ranking (' || s.ranking || ')',
    'Dedicated International Student Admissions & Visa Office',
    'Modern Research Labs, Libraries & Innovation Hubs',
    'Career Services & Global Employer Network (' || c.country_name || ')'
  ]::TEXT[]),
  'https://logo.clearbit.com/' || s.domain,
  'published',
  s.is_featured
FROM seed s
JOIN countries c ON c.country_code = s.country_code
ON CONFLICT DO NOTHING;

COMMIT;